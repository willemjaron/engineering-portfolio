function d = stringData(tensionScale)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Function Name: stringData
%
% Description:
%   Measurement data for the linear-density comparison study, with the
%   instrument uncertainty of every quantity declared alongside it.
%
%   Two independent methods are used to measure the same quantity, the
%   linear mass density mu of a string:
%
%     DIRECT (gravimetric)  mu = m / L
%         one mass measurement, one length measurement.
%
%     DYNAMIC (wave speed)  T = mu * v^2   =>  mu = slope of T vs v^2
%         from the transverse wave equation v = sqrt(T/mu). Multiple
%         tension/velocity pairs give a regression slope rather than a
%         single ratio, so this method has more information in it and is
%         the one that carries a meaningful goodness-of-fit.
%
%   Declaring uncertainties here rather than in the analysis keeps the
%   measurement model separate from the estimator, so the same fitting code
%   can be re-run against a repeat experiment by editing this file only.
%
% Inputs:
%   tensionScale - multiplier applied to the recorded tension column,
%                  default 1. See the UNIT PROVENANCE note below; this
%                  exists so a suspected unit error can be tested without
%                  editing the recorded numbers.
%
% Outputs:
%   d - struct array (one element per string) with fields
%       .name .L .m .T .v and the matching .u_* standard uncertainties,
%       plus .tensionScale
%
% UNIT PROVENANCE (read before using these numbers)
%   The tension column below is transcribed from the original lab sheet in
%   newtons. The dynamic and direct methods disagree by a factor of several
%   hundred, and unitAudit.m quantifies that. The recorded tensions
%   (1-2 mN, i.e. 0.1-0.2 gram-force) are far too small to tension a
%   string to the recorded wave speeds, so the column is almost certainly
%   mis-scaled. The raw values are preserved verbatim rather than quietly
%   "fixed", because guessing at a factor would fabricate a result.
%
% Author: Willem Jaron
% Date: August 2026
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    if nargin < 1 || isempty(tensionScale), tensionScale = 1; end

    %% --- Instrument uncertainties (standard, k = 1) ---------------------
    u_m_abs   = 2.0e-5;   % Balance, 0.02 g                            (kg)
    u_L_abs   = 2.0e-3;   % Metre rule, 2 mm over the span             (m)
    u_T_rel   = 0.025;    % Spring scale / hanging mass, 2.5% of reading
    u_v_rel   = 0.030;    % Wave speed from f and L, 3% of reading

    %% --- Recorded measurements ------------------------------------------
    names = {'Bright White', 'Blue Monofilament', 'Yarn'};
    L     = [1.157,  1.230,  1.189];              % Span length      (m)
    m     = [0.0019, 0.0012, 0.004195];           % Total mass       (kg)

    T = { [0.0010, 0.0015, 0.0020], ...           % Bright White     (N)
          [0.0010, 0.0014, 0.0018], ...           % Blue Monofilament
          [0.0010, 0.0016, 0.0022] };             % Yarn

    v = { [14, 18, 22], ...                       % Bright White     (m/s)
          [27, 35, 43], ...                       % Blue Monofilament
          [13, 15, 17] };                         % Yarn

    %% --- Assemble -------------------------------------------------------
    d = struct('name', {}, 'L', {}, 'm', {}, 'T', {}, 'v', {}, ...
               'u_L', {}, 'u_m', {}, 'u_T', {}, 'u_v', {}, ...
               'tensionScale', {});

    for k = 1:numel(names)
        Tk = T{k} * tensionScale;
        vk = v{k};

        % Resolution component: half of the last recorded digit, combined
        % in quadrature with the relative instrument term.
        resT = 0.5 * 10^floor(log10(min(T{k}))) * tensionScale;
        resV = 0.5;

        d(k).name = names{k};
        d(k).L    = L(k);
        d(k).m    = m(k);
        d(k).T    = Tk;
        d(k).v    = vk;
        d(k).u_L  = u_L_abs;
        d(k).u_m  = u_m_abs;
        d(k).u_T  = sqrt((u_T_rel * Tk).^2 + resT^2);
        d(k).u_v  = sqrt((u_v_rel * vk).^2 + resV^2);
        d(k).tensionScale = tensionScale;
    end

end
