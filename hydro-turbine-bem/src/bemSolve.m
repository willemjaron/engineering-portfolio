function res = bemSolve(U, omega, pitch_deg, cfg, geom)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Function Name: bemSolve
%
% Description:
%   Blade Element Momentum (BEM) solver for an axial-flow hydrokinetic
%   rotor. Equates the momentum-theory loads on each annular streamtube to
%   the 2-D section loads on the blade elements passing through it, and
%   iterates the axial (a) and tangential (a') induction factors to
%   convergence.
%
%   Corrections included, and why each one matters here:
%     * Prandtl tip AND hub loss  - a 3-blade, 0.25 m rotor has a large
%                                   hub-to-tip ratio, so hub loss is not
%                                   negligible the way it is on a utility
%                                   scale wind turbine.
%     * Buhl (2005) Glauert       - momentum theory is invalid once
%       correction                  a > ~0.4; without this the solver
%                                   reports Cp above the Betz limit.
%     * Under-relaxed fixed point - the a/a' map is not a contraction near
%                                   stall; raw substitution oscillates.
%     * Cavitation margin         - the check that separates a water
%                                   turbine from a rescaled wind turbine.
%
% Inputs:
%   U         - free-stream velocity                             (m/s)
%   omega     - rotor angular velocity                           (rad/s)
%   pitch_deg - collective blade pitch, positive feathers         (deg)
%   cfg       - configuration struct from turbineConfig
%   geom      - geometry struct from bladeGeometry
%
% Outputs:
%   res - struct with rotor-level scalars (.Cp .Ct .P .Q .T .lambda) and
%         spanwise arrays (.a .aprime .alpha .phi .Cl .Cd .Vrel .Re
%         .cavMargin .dFn .dFt), plus .converged and .iters diagnostics.
%
% Author: Willem Jaron
% Date: August 2026
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    rho  = cfg.fluid.rho;
    R    = geom.R;
    B    = geom.B;
    r    = geom.r;
    dr   = geom.dr;
    c    = geom.chord;
    beta = geom.twist + pitch_deg;      % Total local blade angle (deg)

    sigma_local = B .* c ./ (2 * pi * r);

    %% Initialise induction factors
    a  = 0.30 * ones(size(r));
    ap = 0.00 * ones(size(r));

    converged = false;
    relax    = cfg.solver.relax;
    errPrev  = inf;
    err      = inf;

    for it = 1:cfg.solver.maxIter

        %% 1. Inflow angle and angle of attack
        Un = U * (1 - a);                 % Axial component at rotor plane
        Ut = omega * r .* (1 + ap);       % Tangential component
        phi = atan2(Un, max(Ut, 1e-9));   % Inflow angle (rad)
        phi = max(phi, 1e-4);             % Guard against sin(phi) -> 0

        alpha = rad2deg(phi) - beta;      % Angle of attack (deg)

        %% 2. Section coefficients
        [Cl, Cd] = sectionPolar(alpha, cfg);

        sphi = sin(phi);  cphi = cos(phi);
        Cn = Cl .* cphi + Cd .* sphi;     % Normal to rotor plane
        Ctan = Cl .* sphi - Cd .* cphi;   % Tangential (drives torque)

        %% 3. Prandtl tip and hub losses
        fTip = (B/2) * (R - r) ./ max(r .* sphi, 1e-9);
        Ftip = (2/pi) * acos(min(1, exp(-fTip)));

        fHub = (B/2) * (r - geom.rHub) ./ max(r .* sphi, 1e-9);
        Fhub = (2/pi) * acos(min(1, exp(-fHub)));

        F = max(Ftip .* Fhub, 1e-4);

        %% 4. Momentum balance -> new induction factors
        % Local thrust coefficient from blade-element loads
        CT_local = sigma_local .* (1 - a).^2 .* Cn ./ max(sphi.^2, 1e-9);

        aNew = 1 ./ (4 * F .* sphi.^2 ./ max(sigma_local .* Cn, 1e-9) + 1);

        % Buhl (2005) empirical correction in the turbulent-wake state
        heavy = CT_local > 0.96 * F;
        if any(heavy)
            Fh = F(heavy);
            CTh = CT_local(heavy);
            disc = CTh .* (50 - 36*Fh) + 12 * Fh .* (3*Fh - 4);
            disc = max(disc, 0);
            aNew(heavy) = (18*Fh - 20 - 3*sqrt(disc)) ./ (36*Fh - 50);
        end

        apNew = 1 ./ (4 * F .* sphi .* cphi ./ max(sigma_local .* Ctan, 1e-9) - 1);

        % Keep the iterate physical
        aNew  = min(max(aNew, -0.5), 0.95);
        apNew = min(max(apNew, -0.9), 5.0);

        %% 5. Adaptively under-relaxed update and convergence test
        err = max(max(abs(aNew - a)), max(abs(apNew - ap)));

        % The a/a' fixed-point map is not a contraction near stall or at
        % extreme tip-speed ratio, where it limit-cycles instead of
        % converging. Back off the step when the residual grows, and creep
        % back up when it is falling, so a single solver setting covers the
        % whole map without hand-tuning each operating point.
        if err > errPrev
            relax = max(0.02, relax * 0.5);
        else
            relax = min(cfg.solver.relax, relax * 1.05);
        end
        errPrev = err;

        a  = a  + relax * (aNew  - a);
        ap = ap + relax * (apNew - ap);

        if err < cfg.solver.tol
            converged = true;
            break
        end
    end

    %% 6. Loads from the converged induction field
    Vrel = sqrt((U*(1-a)).^2 + (omega*r.*(1+ap)).^2);

    dFn = 0.5 * rho * Vrel.^2 .* B .* c .* Cn;    % Thrust  per unit span (N/m)
    dFt = 0.5 * rho * Vrel.^2 .* B .* c .* Ctan;  % Tangent per unit span (N/m)

    T = sum(dFn .* dr);                 % Rotor thrust                    (N)
    Q = sum(r .* dFt .* dr);            % Rotor torque                    (N*m)
    P = omega * Q;                      % Mechanical shaft power          (W)

    Aswept = pi * R^2;
    Cp = P / max(0.5 * rho * Aswept * U^3, eps);
    Ct = T / max(0.5 * rho * Aswept * U^2, eps);

    %% 7. Cavitation and Reynolds diagnostics
    % Local static pressure at hub depth; blade sees the suction peak Cp_min
    p_local = cfg.fluid.p_atm + rho * cfg.fluid.g * cfg.rotor.submergence;
    sigma_cav = (p_local - cfg.fluid.p_vap) ./ max(0.5 * rho * Vrel.^2, eps);
    cavMargin = sigma_cav + cfg.blade.Cp_min;   % > 0 means cavitation-free

    Re = Vrel .* c / cfg.fluid.nu;

    %% 8. Package
    res = struct( ...
        'Cp', Cp, 'Ct', Ct, 'P', P, 'Q', Q, 'T', T, ...
        'lambda', omega * R / max(U, eps), 'omega', omega, 'U', U, ...
        'pitch', pitch_deg, ...
        'a', a, 'aprime', ap, 'alpha', alpha, 'phi', rad2deg(phi), ...
        'Cl', Cl, 'Cd', Cd, 'Vrel', Vrel, 'Re', Re, ...
        'sigma_cav', sigma_cav, 'cavMargin', cavMargin, ...
        'dFn', dFn, 'dFt', dFt, 'F', F, ...
        'converged', converged, 'iters', it, 'residual', err);

end
