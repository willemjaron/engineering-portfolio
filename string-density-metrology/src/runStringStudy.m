function results = runStringStudy(outRoot)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Function Name: runStringStudy
%
% Description:
%   Master driver for the string linear-density metrology study. Measures
%   mu for three strings by two independent methods, propagates the
%   measurement uncertainty of each, tests whether the two methods agree
%   in the formal metrological sense, and audits the data set for the
%   structure of any disagreement.
%
%   The study deliberately reports a NEGATIVE result on the as-recorded
%   data. The two methods disagree by two to three orders of magnitude,
%   which no amount of curve fitting can rescue, and the honest deliverable
%   is the diagnosis plus the exact re-measurement needed - not a polished
%   table of numbers that are known to be wrong.
%
% Inputs:
%   outRoot - project root (optional; defaults to the parent of src/)
%
% Outputs:
%   results - struct with .fits .audit .hypothesis and the run metadata,
%             also saved to results/stringResults.mat
%
% Author: Willem Jaron
% Date: August 2026
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    if nargin < 1 || isempty(outRoot)
        outRoot = fileparts(fileparts(mfilename('fullpath')));
    end
    figDir = fullfile(outRoot,'figures');
    resDir = fullfile(outRoot,'results');
    if ~exist(figDir,'dir'), mkdir(figDir); end
    if ~exist(resDir,'dir'), mkdir(resDir); end

    t0 = tic;
    banner('STRING LINEAR DENSITY - TWO-METHOD COMPARISON');

    %% ============ STAGE 1: fit both methods, as recorded ================
    banner('STAGE 1  Measurement and uncertainty propagation (as recorded)');
    d = stringData();
    fits = fitLinearDensity(d(1));
    for k = 2:numel(d)
        fits(k) = fitLinearDensity(d(k));
    end

    fprintf('\n  %-20s %-24s %-24s %8s %6s\n', 'String', ...
        'mu direct (kg/m)','mu dynamic (kg/m)','ratio','|En|');
    fprintf('  %s\n', repmat('-',1,88));
    for k = 1:numel(fits)
        f = fits(k);
        fprintf('  %-20s %.4e +/- %.1e   %.4e +/- %.1e %8.0f %6.1f\n', ...
            f.name, f.direct.mu, f.direct.u_mu, ...
            f.dynamic.mu, f.dynamic.u_mu, f.ratio, f.En);
    end
    fprintf('  %s\n', repmat('-',1,88));
    fprintf('  |En| <= 1 means the two methods agree within their stated uncertainty.\n');

    fprintf('\n  Regression quality (dynamic method):\n');
    for k = 1:numel(fits)
        f = fits(k);
        fprintf('    %-20s R2(origin) = %6.4f   chi2_red = %8.2f   %s\n', ...
            f.name, f.dynamic.r2, f.dynamic.chi2red, ...
            ternary(f.intercept.significant, ...
                'intercept SIGNIFICANT - systematic offset present', ...
                'no evidence of an intercept (consistent with T = mu v^2)'));
    end
    if fits(1).intercept.lowPower
        fprintf(['    NOTE: 3 points per string leaves %d degree of freedom, so the\n' ...
                 '    intercept test has very little power. Five or six tensions per\n' ...
                 '    string would make this diagnostic meaningful.\n'], ...
                 fits(1).intercept.dof);
    end

    %% ============ STAGE 2: data audit ===================================
    banner('STAGE 2  Automated consistency audit');
    audit = unitAudit(fits);
    fprintf('  Verdict          : %s\n', audit.verdict);
    fprintf('  Ratios (direct/dynamic) : %s\n', ...
        strjoin(arrayfun(@(x) sprintf('%.0f',x), audit.ratios, ...
        'UniformOutput', false), ', '));
    fprintf('  Common factor    : %.0f\n', audit.k_common);
    fprintf('  Log-ratio spread : %.3f (threshold %.3f)\n', ...
        audit.logSpread, log(2));
    fprintf('\n  %s\n', wrapText(audit.message, 70, '  '));

    %% ============ STAGE 3: what the tensions should have been ==========
    banner('STAGE 3  Required tension for physical consistency');
    fprintf('  %-20s %-22s %-22s\n', 'String', 'Recorded T (N)', 'Required T (N)');
    fprintf('  %s\n', repmat('-',1,66));
    reqTable = cell(numel(d),1);
    for k = 1:numel(d)
        Treq = fits(k).direct.mu * d(k).v.^2;
        reqTable{k} = Treq;
        fprintf('  %-20s %-22s %-22s\n', d(k).name, ...
            sprintf('%.4f - %.4f', min(d(k).T), max(d(k).T)), ...
            sprintf('%.3f - %.3f', min(Treq), max(Treq)));
    end
    fprintf('  %s\n', repmat('-',1,66));
    fprintf(['  The required tensions are ordinary bench values (0.3-1.8 N,\n' ...
             '  i.e. 30-180 g hanging mass). The recorded column is 0.1-0.2 gram-force,\n' ...
             '  which could not tension a string at all - so the fault is in the\n' ...
             '  tension column, not in the wave-speed measurements.\n']);

    %% ============ STAGE 4: scale hypothesis =============================
    banner('STAGE 4  Scale-correction hypothesis (UNVERIFIED)');
    kHyp = round(audit.k_common);
    dH = stringData(kHyp);
    fitsH = fitLinearDensity(dH(1));
    for k = 2:numel(dH)
        fitsH(k) = fitLinearDensity(dH(k));
    end
    auditH = unitAudit(fitsH);

    fprintf(['  Re-running with the tension column scaled by %d, to test whether a\n' ...
             '  single unit error explains the gap. This is a HYPOTHESIS TEST, not a\n' ...
             '  correction - the scaled numbers are not reportable until the original\n' ...
             '  lab sheet confirms the units.\n\n'], kHyp);
    fprintf('  %-20s %10s %10s\n', 'String', '|En| before', '|En| after');
    fprintf('  %s\n', repmat('-',1,44));
    for k = 1:numel(fits)
        fprintf('  %-20s %10.1f %10.1f\n', fits(k).name, fits(k).En, fitsH(k).En);
    end
    fprintf('  %s\n', repmat('-',1,44));
    fprintf('  Verdict after scaling: %s\n', auditH.verdict);
    if ~auditH.allAgree
        fprintf(['  Rescaling alone does NOT reconcile the two methods, so the data set\n' ...
                 '  has a per-string problem as well as a scale problem. Re-measurement\n' ...
                 '  is required.\n']);
    end

    %% ============ FIGURES AND OUTPUT ====================================
    banner('Writing figures and results');
    figRegression(d, fits, figDir);
    figResiduals(fits, figDir);
    figComparison(fits, audit, figDir);
    figAudit(d, fits, audit, reqTable, figDir);

    results = struct('data', d, 'fits', fits, 'audit', audit, ...
                     'hypothesis', struct('scale', kHyp, 'fits', fitsH, ...
                                          'audit', auditH), ...
                     'runtime_s', toc(t0), 'timestamp', datetime('now'));

    save(fullfile(resDir,'stringResults.mat'), 'results');
    writeSummary(results, fullfile(resDir,'measurement_report.txt'));

    nm = arrayfun(@(f) string(f.name), fits)';
    writetable(table(nm, [fits.En]', ...
        arrayfun(@(f) f.direct.mu, fits)', ...
        arrayfun(@(f) f.direct.u_mu, fits)', ...
        arrayfun(@(f) f.dynamic.mu, fits)', ...
        arrayfun(@(f) f.dynamic.u_mu, fits)', ...
        arrayfun(@(f) f.ratio, fits)', ...
        'VariableNames', {'String','En','mu_direct','u_direct', ...
                          'mu_dynamic','u_dynamic','ratio'}), ...
        fullfile(resDir,'linear_density_results.csv'));

    banner(sprintf('COMPLETE in %.1f s - verdict: %s', ...
        results.runtime_s, audit.verdict));

end

%% ========================= FIGURES ======================================

function figRegression(d, fits, figDir)
    n = numel(d);
    f = newFig([1250 420]);
    tl = tiledlayout(f,1,n,'TileSpacing','compact','Padding','compact');

    for k = 1:n
        nexttile
        x = fits(k).dynamic.x;  y = fits(k).dynamic.y;
        ux = 2*d(k).v(:).*d(k).u_v(:);  uy = d(k).u_T(:);

        errorbar(x, y, uy, uy, ux, ux, 'o', 'MarkerFaceColor',[0.1 0.35 0.7], ...
            'MarkerEdgeColor','k','LineWidth',1.2,'CapSize',6); hold on

        xf = linspace(0, max(x)*1.08, 100);
        plot(xf, fits(k).dynamic.mu*xf, '-', 'LineWidth', 2.2, 'Color',[0.85 0.33 0.10]);

        % 95% band on the slope
        yUp = (fits(k).dynamic.mu + 2*fits(k).dynamic.u_mu)*xf;
        yLo = (fits(k).dynamic.mu - 2*fits(k).dynamic.u_mu)*xf;
        patch([xf flip(xf)], [yUp flip(yLo)], [0.85 0.33 0.10], ...
            'FaceAlpha',0.15,'EdgeColor','none');

        xlabel('v^2  (m^2/s^2)'); ylabel('Tension T  (N)');
        title(sprintf('%s\n\\mu = %.3e kg/m,  R^2 = %.4f', ...
            d(k).name, fits(k).dynamic.mu, fits(k).dynamic.r2));
        grid on; xlim([0 max(x)*1.08]);
        legend({'measured (2-D error bars)','weighted fit through origin', ...
                '95% slope band'}, 'Location','northwest','FontSize',8);
    end

    title(tl, ['Dynamic method: T = \mu v^2, weighted least squares through ' ...
        'the origin with errors in both variables'], 'FontWeight','bold');
    saveFig(f, figDir, '01_wave_speed_regression');
end

function figResiduals(fits, figDir)
    n = numel(fits);
    f = newFig([1250 400]);
    tl = tiledlayout(f,1,n,'TileSpacing','compact','Padding','compact');

    for k = 1:n
        nexttile
        x = fits(k).dynamic.x;
        r = fits(k).dynamic.residuals;
        uy = 1./sqrt(fits(k).dynamic.w);
        zr = r ./ uy;                       % Standardised residual

        stem(x, zr, 'filled','LineWidth',1.5,'MarkerSize',7); hold on
        yline(0,'k-','LineWidth',1);
        yline([-2 2],'r--','LineWidth',1.3);
        xlabel('v^2  (m^2/s^2)'); ylabel('Standardised residual');
        title(sprintf('%s   (\\chi^2_{red} = %.2f)', ...
            fits(k).name, fits(k).dynamic.chi2red));
        grid on; ylim([-max(4,max(abs(zr))*1.2) max(4,max(abs(zr))*1.2)]);
    end

    title(tl, ['Residual analysis - points beyond \pm2 are inconsistent with ' ...
        'the declared measurement uncertainty'],'FontWeight','bold');
    saveFig(f, figDir, '02_residuals');
end

function figComparison(fits, audit, figDir)
    n = numel(fits);
    names = arrayfun(@(f) string(f.name), fits);
    muD = arrayfun(@(f) f.direct.mu,  fits);
    muW = arrayfun(@(f) f.dynamic.mu, fits);
    uD  = 2*arrayfun(@(f) f.direct.u_mu,  fits);
    uW  = 2*arrayfun(@(f) f.dynamic.u_mu, fits);

    f = newFig([1150 440]);
    tl = tiledlayout(f,1,2,'TileSpacing','compact','Padding','compact');

    nexttile
    xc = 1:n;
    b = bar(xc, [muD(:) muW(:)], 'grouped'); hold on
    off = 0.15;
    errorbar(xc-off, muD, uD, 'k','LineStyle','none','LineWidth',1.3,'CapSize',8);
    errorbar(xc+off, muW, uW, 'k','LineStyle','none','LineWidth',1.3,'CapSize',8);
    set(gca,'XTick',xc,'XTickLabel',names,'YScale','log');
    ylabel('Linear density \mu  (kg/m)');
    legend({'Direct  m/L','Dynamic  T/v^2'},'Location','northwest');
    title('Method comparison (log scale, error bars = U_{95})');
    grid on

    nexttile
    bE = barh(categorical(names, flip(names)), audit.En);
    bE.FaceColor = 'flat';
    cD = repmat([0.80 0.25 0.20], n, 1);
    ok = audit.En <= 1;
    if any(ok), cD(ok,:) = repmat([0.20 0.65 0.30], nnz(ok), 1); end
    bE.CData = cD;
    set(gca,'XScale','log');
    xline(1,'k--','LineWidth',2,'Label','agreement threshold |E_n| = 1');
    xlabel('Normalised error |E_n|  (ISO 13528)');
    title(sprintf('Agreement test - verdict: %s', audit.verdict));
    grid on

    title(tl,'Do the two methods measure the same quantity?','FontWeight','bold');
    saveFig(f, figDir, '03_method_comparison');
end

function figAudit(d, fits, audit, reqTable, figDir)
    n = numel(d);
    f = newFig([1150 440]);
    tl = tiledlayout(f,1,2,'TileSpacing','compact','Padding','compact');

    nexttile
    names = arrayfun(@(x) string(x.name), fits);
    bar(categorical(names, names), audit.ratios); hold on
    yline(audit.k_common,'r--','LineWidth',2, ...
        'Label',sprintf('geometric mean = %.0f', audit.k_common));
    ylabel('\mu_{direct} / \mu_{dynamic}');
    title(sprintf(['Disagreement structure\nlog-spread %.2f vs threshold %.2f ' ...
        '-> %s'], audit.logSpread, log(2), ...
        ternary(audit.scaleErrorLikely,'common scale','no common scale')));
    grid on

    nexttile
    hold on
    cols = lines(n);
    for k = 1:n
        plot(d(k).v.^2, d(k).T, 'o--','Color',cols(k,:), ...
            'MarkerFaceColor',cols(k,:),'LineWidth',1.5, ...
            'DisplayName',sprintf('%s - recorded', d(k).name));
        plot(d(k).v.^2, reqTable{k}, 's-','Color',cols(k,:), ...
            'MarkerFaceColor','w','LineWidth',2, ...
            'DisplayName',sprintf('%s - required', d(k).name));
    end
    set(gca,'YScale','log');
    xlabel('v^2  (m^2/s^2)'); ylabel('Tension T  (N)');
    title('Recorded vs physically required tension');
    legend('Location','eastoutside','FontSize',8); grid on

    title(tl,'Data audit','FontWeight','bold');
    saveFig(f, figDir, '04_data_audit');
end

%% ========================= HELPERS ======================================

function f = newFig(sz)
    f = figure('Visible','off','Color','w','Position',[100 100 sz]);
    try, theme(f,'light'); catch, end
    set(f,'DefaultAxesFontSize',10,'DefaultAxesBox','on');
end

function saveFig(f, figDir, name)
    exportgraphics(f, fullfile(figDir,[name '.png']),'Resolution',200);
    exportgraphics(f, fullfile(figDir,[name '.pdf']),'ContentType','vector');
    close(f);
    fprintf('  [figure] %s\n', name);
end

function banner(msg)
    fprintf('\n%s\n%s\n%s\n', repmat('=',1,72), msg, repmat('=',1,72));
end

function out = ternary(c,a,b)
    if c, out = a; else, out = b; end
end

function s = wrapText(txt, width, indent)
    words = strsplit(txt, ' ');
    lines = {}; cur = '';
    for i = 1:numel(words)
        if isempty(cur)
            cur = words{i};
        elseif numel(cur) + 1 + numel(words{i}) <= width
            cur = [cur ' ' words{i}]; %#ok<AGROW>
        else
            lines{end+1} = cur; %#ok<AGROW>
            cur = words{i};
        end
    end
    if ~isempty(cur), lines{end+1} = cur; end
    s = strjoin(lines, [newline indent]);
end

function writeSummary(R, path)
    fid = fopen(path,'w');
    c = onCleanup(@() fclose(fid));
    p = @(varargin) fprintf(fid, varargin{:});

    p('STRING LINEAR DENSITY - MEASUREMENT REPORT\n');
    p('Generated %s by runStringStudy.m\n', ...
        char(string(R.timestamp,'yyyy-MM-dd HH:mm')));
    p('%s\n\n', repmat('-',1,68));

    p('METHODS\n');
    p('  Direct  : mu = m/L, uncertainty by GUM propagation\n');
    p('  Dynamic : T = mu v^2, weighted least squares through the origin\n');
    p('            with errors in both variables (effective variance)\n');
    p('  Agreement tested with the ISO 13528 normalised error En.\n\n');

    p('RESULTS (as recorded)\n');
    for k = 1:numel(R.fits)
        f = R.fits(k);
        p('  %s\n', f.name);
        p('    mu direct   : %.4e +/- %.2e kg/m  (%.1f%% rel)\n', ...
            f.direct.mu, f.direct.u_mu, 100*f.direct.u_rel);
        p('    mu dynamic  : %.4e +/- %.2e kg/m  (%.1f%% rel)\n', ...
            f.dynamic.mu, f.dynamic.u_mu, 100*f.dynamic.u_rel);
        p('    R^2         : %.4f     chi2_red : %.2f\n', ...
            f.dynamic.r2, f.dynamic.chi2red);
        p('    ratio       : %.0f      |En| : %.1f  -> %s\n\n', ...
            f.ratio, f.En, ternary(f.agree,'AGREE','DISAGREE'));
    end

    p('AUDIT\n');
    p('  Verdict           : %s\n', R.audit.verdict);
    p('  Common factor     : %.0f\n', R.audit.k_common);
    p('  Log-ratio spread  : %.3f (threshold %.3f)\n\n', ...
        R.audit.logSpread, log(2));
    p('  %s\n\n', R.audit.message);

    p('SCALE HYPOTHESIS (tension x %d, UNVERIFIED)\n', R.hypothesis.scale);
    p('  Verdict after scaling : %s\n', R.hypothesis.audit.verdict);
    p('  |En| after scaling    : %s\n\n', ...
        strjoin(arrayfun(@(x) sprintf('%.1f',x), ...
        R.hypothesis.audit.En, 'UniformOutput', false), ', '));

    p('CONCLUSION\n');
    if R.audit.allAgree
        p('  The two methods are consistent. Either may be used.\n');
    else
        p('  The as-recorded data cannot support a linear-density result.\n');
        p('  Action required: confirm the units of the tension column against\n');
        p('  the original lab sheet, then re-measure at least one string to\n');
        p('  break the ambiguity. The direct method (m/L) is the more reliable\n');
        p('  of the two here - it depends on only two measurements, both of\n');
        p('  which are internally consistent and give sensible values for\n');
        p('  string of this type.\n');
    end
    p('\nRuntime %.1f s\n', R.runtime_s);
end
