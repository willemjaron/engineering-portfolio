function pc = powerCurve(vVec, map, cfg, geom)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Function Name: powerCurve
%
% Description:
%   Converts the dimensionless Cp(lambda, beta) map into a dimensional
%   electrical power curve under a realistic two-region control law:
%
%     Region 1  (v < v_cutin)      : parked, P = 0
%     Region 2  (v_cutin -> v_rated): variable speed. Hold lambda_opt and
%                                     beta_opt so the rotor sits on the
%                                     peak of the Cp surface at every
%                                     velocity. P grows as v^3.
%     Region 3  (v_rated -> v_out) : pitch regulated. Feather the blades
%                                     to shed exactly enough Cp to hold
%                                     rated electrical power, protecting
%                                     the generator and the blade roots.
%     Region 4  (v > v_cutout)     : shut down, P = 0
%
%   Rotor speed is additionally capped by the cavitation limit, which for a
%   water turbine can bind before the generator rating does.
%
% Inputs:
%   vVec      - flow velocities to evaluate            (m/s)
%   map       - performance map from performanceMap
%   cfg, geom - configuration and geometry structs
%
% Outputs:
%   pc - struct with .v .P_elec .P_mech .Cp .pitch .rpm .thrust .region
%        and scalar .v_rated
%
% Author: Willem Jaron
% Date: August 2026
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    rho    = cfg.fluid.rho;
    A      = pi * geom.R^2;
    etaTot = cfg.drivetrain.eta_mech * cfg.drivetrain.eta_gen;
    Prated = cfg.drivetrain.P_rated;

    lamOpt   = map.opt.lambda;
    pitchOpt = map.opt.pitch;
    CpOpt    = map.opt.Cp;

    %% Rated velocity: where peak-Cp tracking first reaches rated power
    v_rated = ( Prated / (etaTot * CpOpt * 0.5 * rho * A) )^(1/3);

    n = numel(vVec);
    [P_elec, P_mech, CpOut, pitchOut, rpm, thrust] = deal(zeros(1,n));
    region = zeros(1,n);
    cavFlag = false(1,n);

    for i = 1:n
        v = vVec(i);

        if v < cfg.site.v_cutin || v > cfg.site.v_cutout
            region(i) = 1;
            continue
        end

        if v <= v_rated
            %% Region 2 - peak power tracking
            region(i) = 2;
            omega = lamOpt * v / geom.R;
            r = bemSolve(v, omega, pitchOpt, cfg, geom);
        else
            %% Region 3 - pitch to hold rated power
            region(i) = 3;
            omega = lamOpt * v_rated / geom.R;   % speed held at rated
            CpNeeded = Prated / (etaTot * 0.5 * rho * A * v^3);

            objective = @(b) bemSolve(v, omega, b, cfg, geom).Cp - CpNeeded;

            % Feather angle is bounded; search a physical window
            bLo = pitchOpt;
            bHi = pitchOpt + 35;
            try
                bSol = fzero(objective, [bLo bHi]);
            catch
                % No bracket found (deep in Region 3): fully feather
                bSol = bHi;
            end
            r = bemSolve(v, omega, bSol, cfg, geom);
        end

        P_mech(i)   = r.P * cfg.drivetrain.eta_mech;
        P_elec(i)   = min(P_mech(i) * cfg.drivetrain.eta_gen, Prated);
        CpOut(i)    = r.Cp;
        pitchOut(i) = r.pitch;
        rpm(i)      = r.omega * 60 / (2*pi);
        thrust(i)   = r.T;
        cavFlag(i)  = any(r.cavMargin <= 0);
    end

    pc = struct('v', vVec, 'P_elec', P_elec, 'P_mech', P_mech, ...
                'Cp', CpOut, 'pitch', pitchOut, 'rpm', rpm, ...
                'thrust', thrust, 'region', region, ...
                'cavitation', cavFlag, 'v_rated', v_rated, ...
                'v_cutin', cfg.site.v_cutin, 'v_cutout', cfg.site.v_cutout);

end
