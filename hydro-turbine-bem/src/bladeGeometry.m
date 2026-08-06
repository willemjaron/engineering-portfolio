function geom = bladeGeometry(cfg)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Function Name: bladeGeometry
%
% Description:
%   Generates the spanwise chord and twist distribution using Betz-optimum
%   rotor theory, then applies a linear taper/twist fit that is actually
%   manufacturable.
%
%   Betz-optimum relations (Manwell, "Wind Energy Explained", Ch. 3):
%       phi(r) = (2/3) * atan(1 / lambda_r)
%       c(r)   = (8*pi*r) / (B*Cl_design) * (1 - cos(phi))
%       twist  = phi - alpha_design
%
%   The idealised chord goes to infinity at the root, so the distribution
%   is clipped at the hub and replaced with a straight-line fit over the
%   outer 70% of span. That is the same compromise commercial blades make:
%   the outer span produces nearly all the torque, and a linear planform
%   can be cut from flat stock or printed without support.
%
% Inputs:
%   cfg - configuration struct from turbineConfig
%
% Outputs:
%   geom - struct with fields:
%          .r        element mid-span radii            (m)
%          .dr       element width                     (m)
%          .chord    chord at each element             (m)
%          .twist    geometric twist at each element   (deg)
%          .solidity local solidity B*c/(2*pi*r)       (-)
%          .sigma    rotor solidity (planform area / swept area) (-)
%          .chordIdeal / .twistIdeal  unfitted Betz distributions
%
% Author: Willem Jaron
% Date: August 2026
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    R      = cfg.rotor.R;
    rHub   = cfg.rotor.hubRatio * R;
    B      = cfg.rotor.B;
    N      = cfg.solver.nElements;
    lambda = cfg.solver.lambda_design;

    %% Discretise the span into equal-width annuli
    edges = linspace(rHub, R, N+1);
    r     = 0.5 * (edges(1:end-1) + edges(2:end));
    dr    = diff(edges);

    %% Ideal Betz-optimum distribution
    lambda_r   = lambda * r / R;
    phi        = (2/3) * atan(1 ./ lambda_r);                 % rad
    chordIdeal = (8 * pi * r) ./ (B * cfg.blade.Cl_design) .* (1 - cos(phi));
    twistIdeal = rad2deg(phi) - cfg.blade.alpha_design;       % deg

    %% Linear fit over the outer 70% of span, then extend inboard
    fitMask = r >= (rHub + 0.30 * (R - rHub));

    pc = polyfit(r(fitMask), chordIdeal(fitMask), 1);
    pt = polyfit(r(fitMask), twistIdeal(fitMask), 1);

    chord = polyval(pc, r);
    twist = polyval(pt, r);

    % Structural floor: root chord cannot be thinner than the tip chord,
    % and the section must be thick enough to carry root bending.
    chord = max(chord, 0.35 * max(chord));

    %% Derived quantities
    solidity = B * chord ./ (2 * pi * r);
    sigma    = B * trapz(r, chord) / (pi * R^2);

    geom = struct( ...
        'r', r, 'dr', dr, 'edges', edges, ...
        'chord', chord, 'twist', twist, ...
        'chordIdeal', chordIdeal, 'twistIdeal', twistIdeal, ...
        'solidity', solidity, 'sigma', sigma, ...
        'R', R, 'rHub', rHub, 'B', B);

end
