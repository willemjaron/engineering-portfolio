function sz = sizeRotor(map, cfg)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Function Name: sizeRotor
%
% Description:
%   Inverts the performance result to answer the actual design question:
%   how big does the rotor have to be to deliver the target electrical
%   power at the design flow velocity, and does that rotor still meet the
%   portability budget?
%
%       P_elec = eta_mech * eta_gen * Cp * 0.5 * rho * pi * R^2 * v^3
%   =>  R      = sqrt( 2 * P_elec / (eta_tot * Cp * rho * pi * v^3) )
%
%   The sensitivity table is the part that matters in a design review: it
%   shows how the required radius moves if the site turns out slower than
%   surveyed, which is the risk that actually sinks small hydro projects.
%
% Inputs:
%   map - performance map from performanceMap (supplies achievable Cp)
%   cfg - configuration struct
%
% Outputs:
%   sz - struct with .R_required .R_asBuilt .margin .sweptArea .bladeMass
%        .sensitivity (table of R vs design velocity)
%
% Author: Willem Jaron
% Date: August 2026
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    etaTot = cfg.drivetrain.eta_mech * cfg.drivetrain.eta_gen;
    Cp     = map.opt.Cp;
    rho    = cfg.fluid.rho;
    Ptgt   = cfg.target.P_elec;
    vDes   = cfg.target.v_design;

    radiusFor = @(P, v) sqrt( 2*P ./ (etaTot * Cp * rho * pi * v.^3) );

    R_required = radiusFor(Ptgt, vDes);
    R_built    = cfg.rotor.R;

    %% Power actually delivered by the as-built rotor at design flow
    P_built = etaTot * Cp * 0.5 * rho * pi * R_built^2 * vDes^3;

    %% Mass estimate for the portability check
    % Blades: solid PLA/glass-filled nylon shell, 3 blades.
    rho_blade = 1240;                  % kg/m^3, printed PLA
    geom      = bladeGeometry(cfg);
    bladeVol  = cfg.rotor.B * trapz(geom.r, geom.chord.^2 * cfg.blade.thickness * 0.68);
    bladeMass = rho_blade * bladeVol;

    % Hub, shaft, generator, nacelle, frame - scaled from the 200 W class
    nacelleMass = 4.2 + 6.0 * (R_built/0.25)^2;
    totalMass   = bladeMass + nacelleMass;

    %% Sensitivity of required radius to design velocity
    vSweep = (1.0:0.25:3.0)';
    Rsweep = radiusFor(Ptgt, vSweep);
    massSweep = rho_blade * cfg.rotor.B * ...
                trapz(geom.r, geom.chord.^2 * cfg.blade.thickness * 0.68) ...
                .* (Rsweep/R_built).^3 + 4.2 + 6.0*(Rsweep/0.25).^2;

    sensitivity = table(vSweep, Rsweep, 2*Rsweep, massSweep, ...
        'VariableNames', {'v_design_mps','R_required_m','Diameter_m','Est_mass_kg'});

    sz = struct('R_required', R_required, 'R_asBuilt', R_built, ...
                'P_atDesign', P_built, 'P_target', Ptgt, ...
                'margin', P_built/Ptgt - 1, ...
                'sweptArea', pi*R_built^2, ...
                'bladeMass', bladeMass, 'totalMass', totalMass, ...
                'massBudget', cfg.target.mass_budget, ...
                'portable', totalMass <= cfg.target.mass_budget, ...
                'sensitivity', sensitivity, 'Cp_used', Cp);

end
