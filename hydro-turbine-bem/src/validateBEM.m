function val = validateBEM(cfg)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Function Name: validateBEM
%
% Description:
%   Verification suite for the BEM solver. A performance number nobody has
%   tried to falsify is not a result, so this runs four independent checks
%   before any figure in the study is trusted:
%
%     TEST 1  Betz bound        - no configuration on the swept map may
%                                 exceed Cp = 16/27. Catches a missing or
%                                 mis-signed Glauert correction.
%     TEST 2  Ideal-rotor limit - with drag suppressed, infinite-blade tip
%                                 loss removed and high tip-speed ratio,
%                                 the solver must recover the actuator-disc
%                                 answer Cp -> 16/27 and a -> 1/3.
%     TEST 3  Grid convergence  - Cp must be insensitive to the number of
%                                 blade elements. Reports the Richardson
%                                 extrapolated value and the discretisation
%                                 error at the production mesh.
%     TEST 4  Momentum closure  - the converged induction field must satisfy
%                                 the annular thrust balance it was derived
%                                 from, to solver tolerance.
%
% Inputs:
%   cfg - configuration struct from turbineConfig
%
% Outputs:
%   val - struct with per-test pass flags, measured values, and .allPassed
%
% Author: Willem Jaron
% Date: August 2026
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    betz = cfg.limits.betz;
    U    = cfg.target.v_design;
    val  = struct();

    %% ---- TEST 1: no operating point exceeds the Betz limit -------------
    geom = bladeGeometry(cfg);
    lam  = 1:0.5:11;
    CpMax = -inf;
    for L = lam
        r = bemSolve(U, L*U/geom.R, 0, cfg, geom);
        CpMax = max(CpMax, r.Cp);
    end
    val.test1.name    = 'Betz bound respected';
    val.test1.Cp_max  = CpMax;
    val.test1.limit   = betz;
    val.test1.passed  = CpMax <= betz + 1e-6;

    %% ---- TEST 2: ideal rotor recovers actuator-disc theory -------------
    ideal = cfg;
    ideal.blade.Cd_min    = 0;      % No profile drag
    ideal.blade.k_induced = 0;
    ideal.rotor.B         = 200;    % Approach infinite blades -> no tip loss
    ideal.rotor.hubRatio  = 0.02;
    ideal.solver.nElements = 120;
    ideal.solver.lambda_design = 14;

    gIdeal = bladeGeometry(ideal);
    rIdeal = bemSolve(U, 14*U/gIdeal.R, 0, ideal, gIdeal);

    % Induction factor away from the root/tip, where theory says a = 1/3
    core = gIdeal.r > 0.25*gIdeal.R & gIdeal.r < 0.95*gIdeal.R;
    aCore = mean(rIdeal.a(core));

    val.test2.name       = 'Ideal rotor -> actuator disc';
    val.test2.Cp_ideal   = rIdeal.Cp;
    val.test2.Cp_theory  = betz;
    val.test2.Cp_error   = abs(rIdeal.Cp - betz)/betz;
    val.test2.a_core     = aCore;
    val.test2.a_theory   = 1/3;
    val.test2.passed     = val.test2.Cp_error < 0.05 && abs(aCore - 1/3) < 0.05;

    %% ---- TEST 3: spanwise grid convergence -----------------------------
    meshes = [10 20 40 80 160];
    CpMesh = zeros(size(meshes));
    for i = 1:numel(meshes)
        c2 = cfg;  c2.solver.nElements = meshes(i);
        g2 = bladeGeometry(c2);
        CpMesh(i) = bemSolve(U, cfg.solver.lambda_design*U/g2.R, 0, c2, g2).Cp;
    end

    % Richardson extrapolation on the three finest meshes (refinement r = 2)
    f1 = CpMesh(end); f2 = CpMesh(end-1); f3 = CpMesh(end-2);
    denom = f2 - f1;
    if abs(denom) > 1e-12
        p = log(abs((f3 - f2)/denom)) / log(2);
    else
        p = 2;
    end
    Cp_exact = f1 + (f1 - f2)/(2^p - 1);

    iProd = find(meshes == cfg.solver.nElements, 1);
    if isempty(iProd), iProd = numel(meshes); end
    gciErr = abs(CpMesh(iProd) - Cp_exact)/max(abs(Cp_exact), eps);

    val.test3.name       = 'Grid convergence';
    val.test3.meshes     = meshes;
    val.test3.Cp         = CpMesh;
    val.test3.order      = p;
    val.test3.Cp_exact   = Cp_exact;
    val.test3.err_atProd = gciErr;
    val.test3.passed     = gciErr < 0.01;

    %% ---- TEST 4: annular momentum closure ------------------------------
    rChk = bemSolve(U, cfg.solver.lambda_design*U/geom.R, 0, cfg, geom);
    sigma_local = geom.B * geom.chord ./ (2*pi*geom.r);
    phi = deg2rad(rChk.phi);
    Cn  = rChk.Cl .* cos(phi) + rChk.Cd .* sin(phi);

    CT_blade = sigma_local .* (1 - rChk.a).^2 .* Cn ./ max(sin(phi).^2, 1e-9);
    CT_mom   = 4 * rChk.F .* rChk.a .* (1 - rChk.a);

    % Compare only where momentum theory is valid (a below the Glauert knee)
    validA = rChk.a < cfg.solver.a_crit;
    resid = max(abs(CT_blade(validA) - CT_mom(validA)));

    val.test4.name     = 'Annular momentum closure';
    val.test4.residual = resid;
    val.test4.passed   = resid < 1e-3;
    val.test4.converged = rChk.converged;

    %% ---- Roll up -------------------------------------------------------
    val.allPassed = val.test1.passed && val.test2.passed && ...
                    val.test3.passed && val.test4.passed;

end
