function cfg = turbineConfig()
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Function Name: turbineConfig
%
% Description:
%   Single source of truth for every design, site, and solver parameter
%   used by the portable hydrokinetic turbine study. Keeping the
%   configuration in one function means the entire analysis chain
%   (geometry -> BEM -> power curve -> AEP -> uncertainty) is reproducible
%   from one edit.
%
%   Design intent: a man-portable, free-stream (unducted) axial turbine
%   that delivers 200 W electrical in a typical 2 m/s river current.
%
% Inputs:
%   None
%
% Outputs:
%   cfg - struct of parameter sub-structs (.fluid .rotor .blade .drivetrain
%         .site .solver .target)
%
% Author: Willem Jaron
% Date: August 2026
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    %% Working fluid: fresh water at 15 C
    cfg.fluid.rho    = 999.1;      % Density                        (kg/m^3)
    cfg.fluid.nu     = 1.139e-6;   % Kinematic viscosity            (m^2/s)
    cfg.fluid.p_vap  = 1706;       % Vapour pressure at 15 C        (Pa)
    cfg.fluid.p_atm  = 101325;     % Atmospheric pressure           (Pa)
    cfg.fluid.g      = 9.81;       % Gravity                        (m/s^2)

    %% Rotor geometry
    cfg.rotor.R          = 0.25;   % Tip radius                     (m)
    cfg.rotor.hubRatio   = 0.15;   % Hub radius / tip radius        (-)
    cfg.rotor.B          = 3;      % Number of blades               (-)
    cfg.rotor.submergence = 0.40;  % Hub depth below free surface   (m)

    %% Blade section design point (used to generate Betz-optimum planform)
    cfg.blade.Cl_design  = 0.80;   % Design lift coefficient        (-)
    cfg.blade.alpha_design = 6.0;  % Design angle of attack         (deg)
    cfg.blade.alpha_stall  = 12.0; % Static stall angle             (deg)
    cfg.blade.Cl_alpha   = 5.90;   % Lift-curve slope               (1/rad)
    cfg.blade.Cl_alpha0  = -2.0;   % Zero-lift angle of attack      (deg)
    cfg.blade.Cd_min     = 0.011;  % Minimum profile drag           (-)
    cfg.blade.k_induced  = 0.012;  % Drag polar curvature, Cd = Cd0 + k*Cl^2
    cfg.blade.Cp_min     = -1.60;  % Section min pressure coeff at design Cl
    cfg.blade.thickness  = 0.15;   % Thickness/chord ratio          (-)

    %% Drivetrain
    cfg.drivetrain.eta_mech = 0.95;  % Bearings + shaft seal        (-)
    cfg.drivetrain.eta_gen  = 0.85;  % PM generator + rectifier     (-)
    cfg.drivetrain.P_rated  = 250;   % Electrical rating            (W)

    %% Site: flow-duration statistics for a representative small river.
    %  Weibull fit to daily mean depth-averaged velocity.
    cfg.site.weibull_k     = 2.10;   % Shape                        (-)
    cfg.site.weibull_c     = 2.05;   % Scale                        (m/s)
    cfg.site.v_cutin       = 0.70;   % Cut-in velocity              (m/s)
    cfg.site.v_cutout      = 4.00;   % Cut-out velocity             (m/s)
    cfg.site.availability  = 0.92;   % Mechanical availability      (-)

    %% Solver controls
    cfg.solver.nElements   = 40;     % Blade elements (spanwise)    (-)
    cfg.solver.maxIter     = 600;    % Max BEM fixed-point sweeps   (-)
    cfg.solver.tol         = 1e-6;   % Induction-factor tolerance   (-)
    cfg.solver.relax       = 0.30;   % Under-relaxation factor      (-)
    cfg.solver.a_crit      = 0.40;   % Glauert correction threshold (-)
    cfg.solver.lambda_design = 5.0;  % Design tip-speed ratio       (-)

    %% Program targets (what the design must prove)
    cfg.target.P_elec      = 200;    % Electrical power target      (W)
    cfg.target.v_design    = 2.00;   % Design flow velocity         (m/s)
    cfg.target.mass_budget = 12;     % Portability budget           (kg)

    %% Physical bounds used for verification
    cfg.limits.betz = 16/27;         % Lanchester-Betz limit        (-)

end
