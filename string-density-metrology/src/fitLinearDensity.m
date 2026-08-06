function fit = fitLinearDensity(rec)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Function Name: fitLinearDensity
%
% Description:
%   Estimates the linear mass density of one string by both available
%   methods and attaches a defensible uncertainty to each.
%
%   DIRECT METHOD
%       mu = m / L, with uncertainty from the GUM law of propagation:
%           (u_mu/mu)^2 = (u_m/m)^2 + (u_L/L)^2
%
%   DYNAMIC METHOD
%       The wave equation gives T = mu * v^2, a straight line through the
%       ORIGIN. Three modelling choices matter here and are all made
%       explicitly:
%
%       1. No intercept. A free intercept has no physical meaning - it
%          would be a tension that produces no wave motion. Fitting one
%          anyway spends a degree of freedom on noise and biases the slope.
%          The intercept model is still fitted, but only as a diagnostic:
%          if its intercept is significant, the experiment has a systematic
%          offset (e.g. pulley friction) that the physics does not allow.
%
%       2. Errors in BOTH variables. v is measured, so x = v^2 carries
%          uncertainty too, and ordinary least squares - which assumes an
%          exact x - underestimates the slope uncertainty. This uses the
%          effective-variance method: each point is weighted by
%              w = 1 / (u_T^2 + mu^2 * u_x^2),     u_x = 2*v*u_v
%          solved by iterating on mu.
%
%       3. Reported uncertainty is the larger of the propagated
%          measurement uncertainty and the observed scatter, so a fit that
%          happens to look tight is not allowed to claim more precision
%          than the instruments can support.
%
% Inputs:
%   rec - one element of the struct array from stringData
%
% Outputs:
%   fit - struct with .direct and .dynamic sub-structs (.mu .u_mu .u_rel),
%         .r2, .residuals, .intercept diagnostics, and .En, the ISO 13528
%         normalised error comparing the two methods.
%
% Author: Willem Jaron
% Date: August 2026
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    %% ---------- DIRECT (gravimetric) ------------------------------------
    mu_d  = rec.m / rec.L;
    u_rel = sqrt( (rec.u_m/rec.m)^2 + (rec.u_L/rec.L)^2 );

    fit.direct.mu    = mu_d;
    fit.direct.u_mu  = mu_d * u_rel;
    fit.direct.u_rel = u_rel;

    %% ---------- DYNAMIC (wave speed regression) -------------------------
    x   = rec.v(:).^2;                 % Independent variable v^2   (m^2/s^2)
    y   = rec.T(:);                    % Dependent variable T       (N)
    u_y = rec.u_T(:);
    u_x = 2 * rec.v(:) .* rec.u_v(:);  % u(v^2) = 2 v u(v)

    n = numel(x);

    % Iterate the effective-variance weights to convergence
    mu_k = sum(x.*y) / sum(x.^2);      % Unweighted starting slope
    for iter = 1:50
        w = 1 ./ (u_y.^2 + (mu_k^2) * u_x.^2);
        mu_new = sum(w .* x .* y) / sum(w .* x.^2);
        if abs(mu_new - mu_k) <= 1e-14 * max(abs(mu_new), eps)
            mu_k = mu_new; break
        end
        mu_k = mu_new;
    end
    mu_dyn = mu_k;

    resid = y - mu_dyn * x;

    % (a) Uncertainty from the declared instrument uncertainties
    u_meas = sqrt(1 / sum(w .* x.^2));

    % (b) Uncertainty from the observed scatter about the fit
    dof = max(n - 1, 1);               % One parameter estimated
    chi2 = sum(w .* resid.^2);
    u_scatter = u_meas * sqrt(chi2 / dof);

    % Report the more conservative of the two
    u_dyn = max(u_meas, u_scatter);

    % Coefficient of determination about the ORIGIN model. R^2 is quoted
    % against the total sum of squares with no mean removed, because the
    % model has no intercept to absorb one.
    ssRes = sum(resid.^2);
    ssTot = sum(y.^2);
    r2_origin = 1 - ssRes/ssTot;

    fit.dynamic.mu       = mu_dyn;
    fit.dynamic.u_mu     = u_dyn;
    fit.dynamic.u_rel    = u_dyn / mu_dyn;
    fit.dynamic.u_meas   = u_meas;
    fit.dynamic.u_scatter = u_scatter;
    fit.dynamic.chi2red  = chi2 / dof;
    fit.dynamic.r2       = r2_origin;
    fit.dynamic.residuals = resid;
    fit.dynamic.x = x;  fit.dynamic.y = y;
    fit.dynamic.w = w;
    fit.dynamic.iters = iter;

    %% ---------- Intercept diagnostic ------------------------------------
    % Fit y = a*x + b and test whether b is distinguishable from zero.
    X  = [x, ones(n,1)];
    W  = diag(w);
    pb = (X'*W*X) \ (X'*W*y);
    covb = inv(X'*W*X);
    residB = y - X*pb;
    s2 = sum(w .* residB.^2) / max(n-2, 1);

    % Standard-error convention (as used by CODATA/PDG): inflate the
    % standard error when the fit is worse than the declared measurement
    % uncertainty, but never deflate it when the fit happens to look
    % tight. With only n-2 = 1 degree of freedom a small residual is far
    % more likely to be luck than genuine precision, and scaling by
    % chi2_red < 1 would manufacture a significant intercept out of noise.
    seB = sqrt(max(s2, 1) * diag(covb));

    dofB = max(n-2, 1);
    tCrit95 = 12.706;   % two-sided t, 95%, 1 dof
    if dofB >= 2, tCrit95 = 4.303; end

    fit.intercept.slope     = pb(1);
    fit.intercept.value     = pb(2);
    fit.intercept.se        = seB(2);
    fit.intercept.tStat     = pb(2) / max(seB(2), eps);
    fit.intercept.dof       = dofB;
    fit.intercept.tCrit     = tCrit95;
    fit.intercept.significant = abs(fit.intercept.tStat) > tCrit95;
    % With 3 points the test has almost no power; a "not significant"
    % result here means "no evidence of an offset", not "no offset".
    fit.intercept.lowPower  = dofB < 3;

    %% ---------- Method comparison (ISO 13528 normalised error) ----------
    % En = |mu_a - mu_b| / sqrt(U_a^2 + U_b^2) with expanded U = 2u.
    % |En| <= 1 means the two methods agree within their stated
    % uncertainties. This is the standard interlaboratory comparison
    % statistic and is far more informative than a bare percent difference,
    % which says nothing about whether a gap is meaningful.
    Ua = 2 * fit.direct.u_mu;
    Ub = 2 * fit.dynamic.u_mu;
    fit.En = abs(fit.direct.mu - fit.dynamic.mu) / sqrt(Ua^2 + Ub^2);
    fit.agree = fit.En <= 1;

    fit.percentDiff = 100 * abs(fit.dynamic.mu - fit.direct.mu) / fit.direct.mu;
    fit.ratio = fit.direct.mu / fit.dynamic.mu;
    fit.name = rec.name;

end
