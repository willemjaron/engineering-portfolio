function [Cl, Cd] = sectionPolar(alpha_deg, cfg)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Function Name: sectionPolar
%
% Description:
%   Lift and drag coefficients for the blade section over the full
%   -180..180 deg angle-of-attack range.
%
%   Two regimes are blended:
%     (1) Attached flow  - linear lift curve with a quadratic drag polar.
%     (2) Post-stall     - Viterna-Corrigan flat-plate extension, which is
%                          the standard way to close a BEM model when
%                          elements near the hub operate deep in stall.
%
%   Without a post-stall model the BEM solver either fails to converge or
%   silently reports optimistic power at low tip-speed ratio, because inner
%   elements sit at 30-70 deg angle of attack during start-up.
%
% Inputs:
%   alpha_deg - angle of attack, scalar or array (deg)
%   cfg       - configuration struct from turbineConfig
%
% Outputs:
%   Cl - lift coefficient, same size as alpha_deg (-)
%   Cd - drag coefficient, same size as alpha_deg (-)
%
% Author: Willem Jaron
% Date: August 2026
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    b = cfg.blade;

    % Wrap angle of attack into -180..180 deg
    a = mod(alpha_deg + 180, 360) - 180;

    %% --- Attached-flow branch -------------------------------------------
    Cl_lin = b.Cl_alpha .* deg2rad(a - b.Cl_alpha0);
    Cd_lin = b.Cd_min + b.k_induced .* Cl_lin.^2;

    %% --- Viterna post-stall coefficients --------------------------------
    aStall = b.alpha_stall;
    ClStall = b.Cl_alpha * deg2rad(aStall - b.Cl_alpha0);
    CdStall = b.Cd_min + b.k_induced * ClStall^2;

    AR = 1 / b.thickness;                 % Effective aspect ratio proxy
    CdMax = 1.11 + 0.018 * AR;            % Viterna flat-plate maximum drag

    A1 = CdMax / 2;
    B1 = CdMax;
    sa = sind(aStall);  ca = cosd(aStall);
    A2 = (ClStall - CdMax * sa * ca) * sa / max(ca^2, 1e-6);
    B2 = (CdStall - CdMax * sa^2) / max(ca, 1e-6);

    aa = abs(a);
    sgn = sign(a); sgn(sgn == 0) = 1;

    Cl_stall = A1 .* sind(2*aa) + A2 .* cosd(aa).^2 ./ max(sind(aa), 1e-6);
    Cd_stall = B1 .* sind(aa).^2 + B2 .* cosd(aa);

    Cl_stall = sgn .* Cl_stall;

    %% --- Blend over a 4 deg window either side of stall -----------------
    % A hard switch puts a kink in dCl/dalpha that stalls the Newton-like
    % fixed point iteration in bemSolve, so blend with a smoothstep.
    w = smoothstep((aa - aStall) / 4);

    Cl = (1 - w) .* Cl_lin + w .* Cl_stall;
    Cd = (1 - w) .* Cd_lin + w .* Cd_stall;

    % Deep-stall floor: drag can never fall below the profile minimum
    Cd = max(Cd, b.Cd_min);

end

function s = smoothstep(x)
% Hermite smoothstep clamped to [0, 1]
    x = min(max(x, 0), 1);
    s = x.^2 .* (3 - 2*x);
end
