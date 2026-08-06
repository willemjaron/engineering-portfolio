function map = performanceMap(lambdaVec, pitchVec, cfg, geom)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Function Name: performanceMap
%
% Description:
%   Builds the Cp(lambda, beta) and Ct(lambda, beta) surfaces that define
%   the rotor. This map is the deliverable a controls engineer actually
%   needs: it fixes the optimal operating line below rated power and the
%   pitch schedule above it.
%
%   Cp is a function of tip-speed ratio and pitch ONLY (it is dimensionless
%   and, at fixed Reynolds number, velocity-independent). Sweeping flow
%   velocity instead of lambda - as a naive script does - conflates a
%   dimensionless rotor property with an operating condition and produces
%   a map that cannot be used for control design.
%
% Inputs:
%   lambdaVec - tip-speed ratios to evaluate            (1 x nL)
%   pitchVec  - collective pitch angles to evaluate     (1 x nB, deg)
%   cfg, geom - configuration and geometry structs
%
% Outputs:
%   map - struct with .Lambda .Pitch (meshgrid), .Cp .Ct (surfaces),
%         .converged mask, and .opt sub-struct holding the global optimum.
%
% Author: Willem Jaron
% Date: August 2026
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    nL = numel(lambdaVec);
    nB = numel(pitchVec);

    Cp   = nan(nB, nL);
    Ct   = nan(nB, nL);
    conv = false(nB, nL);
    cavOK = false(nB, nL);

    % Reference velocity for the sweep. Cp is velocity-independent to
    % within Reynolds effects, so any representative speed works; the
    % design speed is used so the Reynolds and cavitation diagnostics
    % reported alongside the map are meaningful.
    U = cfg.target.v_design;

    for j = 1:nB
        for i = 1:nL
            omega = lambdaVec(i) * U / geom.R;
            r = bemSolve(U, omega, pitchVec(j), cfg, geom);
            Cp(j,i)   = r.Cp;
            Ct(j,i)   = r.Ct;
            conv(j,i) = r.converged;
            cavOK(j,i) = all(r.cavMargin > 0);
        end
    end

    % Negative Cp means the rotor is absorbing power, not producing it.
    Cp(Cp < 0) = 0;

    [Lambda, Pitch] = meshgrid(lambdaVec, pitchVec);

    %% Locate the global optimum
    [CpMax, idx] = max(Cp(:));
    [jOpt, iOpt] = ind2sub(size(Cp), idx);

    opt.Cp     = CpMax;
    opt.lambda = lambdaVec(iOpt);
    opt.pitch  = pitchVec(jOpt);
    opt.Ct     = Ct(jOpt, iOpt);
    opt.betzFraction = CpMax / cfg.limits.betz;

    map = struct('lambda', lambdaVec, 'pitch', pitchVec, ...
                 'Lambda', Lambda, 'Pitch', Pitch, ...
                 'Cp', Cp, 'Ct', Ct, 'converged', conv, ...
                 'cavitationFree', cavOK, 'opt', opt, 'U_ref', U);

end
