function aep = annualEnergy(pc, cfg)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Function Name: annualEnergy
%
% Description:
%   Convolves the power curve with the site flow-duration distribution to
%   get annual energy production, capacity factor, and the velocity band
%   that actually contributes the energy.
%
%   Peak power is the number that gets quoted; AEP is the number that
%   decides whether a machine is worth building. A rotor tuned for 4 m/s
%   can lose to one tuned for 1.8 m/s if the river only runs fast 3% of
%   the year, and only this calculation shows that.
%
%   Site velocity is modelled as a two-parameter Weibull distribution,
%   the standard fit for both wind and river flow-duration data:
%       f(v) = (k/c) * (v/c)^(k-1) * exp(-(v/c)^k)
%
% Inputs:
%   pc  - power curve struct from powerCurve
%   cfg - configuration struct
%
% Outputs:
%   aep - struct with .kWh_year .capacityFactor .pdf .cdf .energyDensity
%         .v_median .hoursAboveCutin .p50_power
%
% Author: Willem Jaron
% Date: August 2026
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    k = cfg.site.weibull_k;
    c = cfg.site.weibull_c;
    v = pc.v;

    %% Weibull probability density of the site velocity
    pdf = (k/c) * (v/c).^(k-1) .* exp(-(v/c).^k);
    pdf(v <= 0) = 0;

    % Normalise over the evaluated range so the discrete sum is a true
    % expectation (the tail beyond v_cutout carries no energy anyway).
    pdf = pdf / trapz(v, pdf);
    cdf = cumtrapz(v, pdf);

    %% Expected power and annual energy
    hoursPerYear = 8760;
    P_expected = trapz(v, pdf .* pc.P_elec);          % W, time-average
    kWh_year = P_expected * hoursPerYear / 1000 * cfg.site.availability;

    capacityFactor = P_expected * cfg.site.availability / cfg.drivetrain.P_rated;

    %% Where the energy actually comes from
    energyDensity = pdf .* pc.P_elec;                 % W per (m/s)
    energyDensity = energyDensity / max(trapz(v, energyDensity), eps);

    %% Descriptive site statistics
    v_median = c * (log(2))^(1/k);
    v_mean   = c * gamma(1 + 1/k);
    hoursAboveCutin = hoursPerYear * exp(-(cfg.site.v_cutin/c)^k);

    aep = struct('kWh_year', kWh_year, ...
                 'capacityFactor', capacityFactor, ...
                 'P_expected', P_expected, ...
                 'pdf', pdf, 'cdf', cdf, 'v', v, ...
                 'energyDensity', energyDensity, ...
                 'v_median', v_median, 'v_mean', v_mean, ...
                 'hoursAboveCutin', hoursAboveCutin, ...
                 'availability', cfg.site.availability);

end
