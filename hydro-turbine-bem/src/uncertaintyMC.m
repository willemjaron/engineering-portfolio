function mc = uncertaintyMC(nSamples, cfg, seed)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Function Name: uncertaintyMC
%
% Description:
%   Monte Carlo propagation of manufacturing and site uncertainty through
%   the BEM model to a distribution of delivered power.
%
%   A single deterministic Cp is a claim about a rotor that was built
%   perfectly and installed in a river that behaves exactly as surveyed.
%   Neither is true. This samples the inputs that are genuinely uncertain
%   for a 3-D printed rotor in a real stream and reports P50 / P90 - the
%   exceedance figures a customer or funder would ask for.
%
%   Sampled variables and justification of the spreads:
%     twist bias      +/- 1.5 deg  : printed-blade angular tolerance
%     chord scale     +/- 4%       : print shrinkage and finishing
%     Cd_min          +/- 25%      : biofouling and surface roughness drift
%     Cl_alpha        +/- 6%       : low-Reynolds lift-slope deficit
%     generator eta   +/- 4%       : winding temperature and load point
%     design velocity +/- 12%      : river survey and seasonal variation
%
% Inputs:
%   nSamples - number of Monte Carlo trials
%   cfg      - baseline configuration struct
%   seed     - RNG seed for reproducibility (optional, default 20260802)
%
% Outputs:
%   mc - struct with .P (samples), .Cp (samples), .P50 .P90 .P10
%        .mean .std .probMeetsTarget, and .sensitivity (rank correlation
%        of each input against output power)
%
% Author: Willem Jaron
% Date: August 2026
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    if nargin < 3 || isempty(seed), seed = 20260802; end
    rng(seed, 'twister');

    %% Sample the uncertain inputs
    twistBias = -1.5 + 3.0*rand(nSamples,1);            % uniform, deg
    chordScl  = 1 + 0.04*randn(nSamples,1)/1.96;        % normal, 95% in +/-4%
    cdScale   = 1 + 0.25*randn(nSamples,1)/1.96;
    claScale  = 1 + 0.06*randn(nSamples,1)/1.96;
    etaGen    = cfg.drivetrain.eta_gen .* (1 + 0.04*randn(nSamples,1)/1.96);
    vDesign   = cfg.target.v_design    .* (1 + 0.12*randn(nSamples,1)/1.96);

    cdScale  = max(cdScale, 0.3);
    chordScl = max(chordScl, 0.7);
    vDesign  = max(vDesign, 0.2);

    P  = zeros(nSamples,1);
    Cp = zeros(nSamples,1);

    lamOpt = cfg.solver.lambda_design;
    etaMech = cfg.drivetrain.eta_mech;
    rho = cfg.fluid.rho;

    for i = 1:nSamples
        c = cfg;
        c.blade.Cd_min   = cfg.blade.Cd_min   * cdScale(i);
        c.blade.Cl_alpha = cfg.blade.Cl_alpha * claScale(i);

        g = bladeGeometry(c);
        g.chord = g.chord * chordScl(i);
        g.twist = g.twist + twistBias(i);

        U = vDesign(i);
        r = bemSolve(U, lamOpt*U/g.R, 0, c, g);

        Cp(i) = r.Cp;
        P(i)  = max(r.P, 0) * etaMech * etaGen(i);
        P(i)  = min(P(i), cfg.drivetrain.P_rated);
    end

    %% Exceedance statistics (P90 = value exceeded 90% of the time)
    q = @(p) empiricalQuantile(P, p);
    mc.P   = P;
    mc.Cp  = Cp;
    mc.P90 = q(0.10);
    mc.P50 = q(0.50);
    mc.P10 = q(0.90);
    mc.mean = mean(P);
    mc.std  = std(P);
    mc.cov  = mc.std / mc.mean;
    mc.probMeetsTarget = mean(P >= cfg.target.P_elec);
    mc.nSamples = nSamples;
    mc.seed = seed;

    %% Global sensitivity: Spearman rank correlation input -> power
    X = [twistBias, chordScl, cdScale, claScale, etaGen, vDesign];
    names = {'Twist bias','Chord scale','Profile drag','Lift slope', ...
             'Generator eta','Flow velocity'};
    rho_s = zeros(1, size(X,2));
    for j = 1:size(X,2)
        rho_s(j) = spearman(X(:,j), P);
    end

    [~, ord] = sort(abs(rho_s), 'descend');
    mc.sensitivity = table(names(ord)', rho_s(ord)', ...
        'VariableNames', {'Input','SpearmanRho'});

end

%% ----------------------------------------------------------------------
%  Base-MATLAB implementations of the two statistics used above.
%  quantile() and corr() live in the Statistics and Machine Learning
%  Toolbox; implementing them here keeps the whole study runnable on a
%  bare MATLAB installation, which matters if someone else wants to
%  reproduce it.
%% ----------------------------------------------------------------------

function q = empiricalQuantile(x, p)
% Linear-interpolation quantile (MATLAB's default "Definition 5" midpoint
% convention: the i-th of n order statistics sits at probability (i-0.5)/n).
    x = sort(x(:));
    n = numel(x);
    if n == 1, q = x; return; end
    pos = p * n + 0.5;
    lo = floor(pos); hi = ceil(pos);
    lo = min(max(lo, 1), n);
    hi = min(max(hi, 1), n);
    w  = pos - floor(pos);
    q  = (1 - w) * x(lo) + w * x(hi);
end

function r = spearman(x, y)
% Spearman rank correlation = Pearson correlation of the tied ranks.
    rx = tiedRanks(x(:));
    ry = tiedRanks(y(:));
    rx = rx - mean(rx);
    ry = ry - mean(ry);
    denom = sqrt(sum(rx.^2) * sum(ry.^2));
    if denom < eps
        r = 0;
    else
        r = sum(rx .* ry) / denom;
    end
end

function rnk = tiedRanks(x)
% Ranks with ties resolved to their average rank.
    n = numel(x);
    [xs, idx] = sort(x);
    rnk = zeros(n,1);
    i = 1;
    while i <= n
        j = i;
        while j < n && xs(j+1) == xs(i)
            j = j + 1;
        end
        rnk(idx(i:j)) = (i + j) / 2;
        i = j + 1;
    end
end
