function audit = unitAudit(fits)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Function Name: unitAudit
%
% Description:
%   Automated consistency check on the measurement set. Two methods that
%   measure the same physical quantity must agree to within their combined
%   uncertainty; when they do not, the size and the STRUCTURE of the
%   disagreement say what kind of error it is.
%
%   The audit distinguishes three cases:
%
%     SCALE ERROR      every string is off by the same factor k. That is
%                      the signature of a unit or calibration mistake in
%                      one instrument, and it is recoverable - one number
%                      fixes the whole data set.
%
%     RANDOM ERROR     the ratios scatter with no common factor. That
%                      points at per-measurement mistakes and the data is
%                      not recoverable by rescaling.
%
%     CONSISTENT       all |En| <= 1, nothing to do.
%
%   The discriminator is the spread of the log-ratios. If a single common
%   factor explains the data, log(ratio) is constant across strings and the
%   spread collapses to measurement noise.
%
%   Building the check into the analysis is the point: the original version
%   of this study printed a 99.7% disagreement in a results table and drew
%   no conclusion from it. A measurement pipeline should refuse to present
%   a number it can show is wrong.
%
% Inputs:
%   fits - struct array from fitLinearDensity, one per string
%
% Outputs:
%   audit - struct with .verdict, .ratios, .k_common, .logSpread,
%           .scaleErrorLikely, .requiredTension, and .message
%
% Author: Willem Jaron
% Date: August 2026
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    n = numel(fits);
    ratios = zeros(1,n);
    En     = zeros(1,n);
    for k = 1:n
        ratios(k) = fits(k).direct.mu / fits(k).dynamic.mu;
        En(k)     = fits(k).En;
    end

    logR = log(ratios);
    k_common  = exp(mean(logR));          % Geometric mean ratio
    logSpread = std(logR);                % Spread of the log-ratios

    % A common scale factor is credible when the ratios agree to within
    % roughly a factor of 2 of each other, i.e. std(log) < log(2).
    scaleErrorLikely = logSpread < log(2);

    allAgree = all(En <= 1);

    if allAgree
        verdict = 'CONSISTENT';
        msg = 'Both methods agree within their combined expanded uncertainties.';
    elseif scaleErrorLikely
        verdict = 'SCALE ERROR';
        msg = sprintf(['Methods disagree by a near-constant factor of %.0f ' ...
            '(spread %.2f in log space). This is the signature of a unit or ' ...
            'calibration error in one instrument, not random noise. Re-run ' ...
            'with stringData(%.0f) once the correct tension units are ' ...
            'confirmed from the lab notebook.'], k_common, logSpread, k_common);
    else
        verdict = 'INCONSISTENT';
        msg = sprintf(['Methods disagree by factors of %.0f to %.0f with no ' ...
            'common scale (spread %.2f in log space). A single unit fix will ' ...
            'not recover this data set - the tension and velocity columns ' ...
            'need to be re-measured or re-transcribed per string.'], ...
            min(ratios), max(ratios), logSpread);
    end

    audit.verdict  = verdict;
    audit.message  = msg;
    audit.ratios   = ratios;
    audit.En       = En;
    audit.k_common = k_common;
    audit.logSpread = logSpread;
    audit.scaleErrorLikely = scaleErrorLikely;
    audit.allAgree = allAgree;

end
