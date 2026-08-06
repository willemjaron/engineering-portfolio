function results = runTurbineStudy(outRoot)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Function Name: runTurbineStudy
%
% Description:
%   Master driver for the portable hydrokinetic turbine study. Runs the
%   full chain end to end and writes every figure, table and report that
%   the project claims:
%
%       verification -> geometry -> Cp(lambda,beta) map -> rotor sizing
%       -> controlled power curve -> annual energy -> Monte Carlo risk
%
%   Reproducibility: `runTurbineStudy` with no arguments regenerates every
%   published artefact from turbineConfig alone. Nothing in the report is
%   typed by hand.
%
% Inputs:
%   outRoot - project root directory (optional; defaults to the parent of
%             the folder containing this file)
%
% Outputs:
%   results - struct aggregating every sub-result, also saved to
%             results/turbineResults.mat
%
% Author: Willem Jaron
% Date: August 2026
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    if nargin < 1 || isempty(outRoot)
        outRoot = fileparts(fileparts(mfilename('fullpath')));
    end
    figDir = fullfile(outRoot, 'figures');
    resDir = fullfile(outRoot, 'results');
    if ~exist(figDir,'dir'), mkdir(figDir); end
    if ~exist(resDir,'dir'), mkdir(resDir); end

    t0 = tic;
    cfg = turbineConfig();
    banner('PORTABLE HYDROKINETIC TURBINE - BEM DESIGN STUDY');

    %% ================= STAGE 0: SOLVER VERIFICATION =====================
    banner('STAGE 0  Solver verification');
    val = validateBEM(cfg);
    reportTest(val.test1, sprintf('Cp_max = %.4f  vs Betz %.4f', ...
        val.test1.Cp_max, val.test1.limit));
    reportTest(val.test2, sprintf('Cp_ideal = %.4f (%.2f%% from 16/27), a_core = %.4f', ...
        val.test2.Cp_ideal, 100*val.test2.Cp_error, val.test2.a_core));
    reportTest(val.test3, sprintf('order p = %.2f, discretisation error = %.3f%%', ...
        val.test3.order, 100*val.test3.err_atProd));
    reportTest(val.test4, sprintf('max annulus residual = %.2e', val.test4.residual));

    if ~val.allPassed
        warning('runTurbineStudy:verification', ...
            'One or more verification tests failed - results below are provisional.');
    end

    %% ================= STAGE 1: BLADE GEOMETRY ==========================
    banner('STAGE 1  Blade geometry');
    geom = bladeGeometry(cfg);
    fprintf('  Rotor radius        : %.3f m  (D = %.3f m)\n', geom.R, 2*geom.R);
    fprintf('  Blades              : %d\n', geom.B);
    fprintf('  Root / tip chord    : %.1f mm / %.1f mm\n', ...
        1000*geom.chord(1), 1000*geom.chord(end));
    fprintf('  Root / tip twist    : %.1f deg / %.1f deg\n', ...
        geom.twist(1), geom.twist(end));
    fprintf('  Rotor solidity      : %.4f\n', geom.sigma);
    figBlade(geom, cfg, figDir);

    %% ================= STAGE 2: PERFORMANCE MAP =========================
    banner('STAGE 2  Cp(lambda, beta) performance map');
    lambdaVec = 1:0.25:10;
    pitchVec  = -6:1:14;
    map = performanceMap(lambdaVec, pitchVec, cfg, geom);

    fprintf('  Peak Cp             : %.4f\n', map.opt.Cp);
    fprintf('  at lambda           : %.2f\n', map.opt.lambda);
    fprintf('  at pitch            : %.1f deg\n', map.opt.pitch);
    fprintf('  Thrust coeff Ct     : %.4f\n', map.opt.Ct);
    fprintf('  Fraction of Betz    : %.1f%%\n', 100*map.opt.betzFraction);
    fprintf('  Converged points    : %d / %d\n', nnz(map.converged), numel(map.converged));
    figMap(map, cfg, figDir);

    %% ================= STAGE 3: DESIGN-POINT SPANWISE ===================
    banner('STAGE 3  Design-point spanwise loading');
    Udes  = cfg.target.v_design;
    omega = map.opt.lambda * Udes / geom.R;
    dp = bemSolve(Udes, omega, map.opt.pitch, cfg, geom);

    fprintf('  Flow velocity       : %.2f m/s\n', Udes);
    fprintf('  Rotor speed         : %.1f rpm\n', omega*60/(2*pi));
    fprintf('  Shaft torque        : %.3f N*m\n', dp.Q);
    fprintf('  Shaft power         : %.1f W\n', dp.P);
    fprintf('  Rotor thrust        : %.1f N\n', dp.T);
    fprintf('  Reynolds (0.75R)    : %.2e\n', interp1(geom.r, dp.Re, 0.75*geom.R));
    fprintf('  Min cavitation marg : %.2f  (>0 = cavitation free)\n', min(dp.cavMargin));
    figSpanwise(dp, geom, cfg, figDir);

    %% ================= STAGE 4: ROTOR SIZING ============================
    banner('STAGE 4  Rotor sizing against the 200 W target');
    sz = sizeRotor(map, cfg);
    fprintf('  Required radius     : %.3f m for %.0f W at %.1f m/s\n', ...
        sz.R_required, sz.P_target, cfg.target.v_design);
    fprintf('  As-built radius     : %.3f m\n', sz.R_asBuilt);
    fprintf('  Power at design pt  : %.1f W  (%+.1f%% vs target)\n', ...
        sz.P_atDesign, 100*sz.margin);
    fprintf('  Estimated mass      : %.1f kg (blades %.1f kg), budget %.0f kg -> %s\n', ...
        sz.totalMass, sz.bladeMass, sz.massBudget, ternary(sz.portable,'PASS','FAIL'));
    disp(sz.sensitivity);

    %% ================= STAGE 5: POWER CURVE =============================
    banner('STAGE 5  Controlled power curve');
    vVec = 0.2:0.1:4.5;
    pc = powerCurve(vVec, map, cfg, geom);
    fprintf('  Cut-in / rated / cut-out : %.2f / %.2f / %.2f m/s\n', ...
        pc.v_cutin, pc.v_rated, pc.v_cutout);
    fprintf('  Peak electrical power    : %.1f W\n', max(pc.P_elec));
    fprintf('  Power at %.1f m/s         : %.1f W\n', ...
        cfg.target.v_design, interp1(pc.v, pc.P_elec, cfg.target.v_design));
    fprintf('  Max rotor thrust         : %.1f N (mooring design load)\n', max(pc.thrust));
    fprintf('  Cavitation onset         : %s\n', ...
        ternary(any(pc.cavitation), 'YES - see figure 5', 'none across envelope'));
    figPowerCurve(pc, cfg, figDir);

    %% ================= STAGE 6: ANNUAL ENERGY ===========================
    banner('STAGE 6  Annual energy production');
    aep = annualEnergy(pc, cfg);
    fprintf('  Site mean / median vel   : %.2f / %.2f m/s\n', aep.v_mean, aep.v_median);
    fprintf('  Hours above cut-in       : %.0f h/yr (%.0f%%)\n', ...
        aep.hoursAboveCutin, 100*aep.hoursAboveCutin/8760);
    fprintf('  Time-average power       : %.1f W\n', aep.P_expected);
    fprintf('  Annual energy            : %.1f kWh/yr\n', aep.kWh_year);
    fprintf('  Capacity factor          : %.1f%%\n', 100*aep.capacityFactor);
    figAEP(pc, aep, cfg, figDir);

    %% ================= STAGE 7: UNCERTAINTY =============================
    banner('STAGE 7  Monte Carlo uncertainty propagation');
    nMC = 600;
    mc = uncertaintyMC(nMC, cfg);
    fprintf('  Trials                   : %d\n', mc.nSamples);
    fprintf('  Mean power               : %.1f W (CoV %.1f%%)\n', mc.mean, 100*mc.cov);
    fprintf('  P90 / P50 / P10          : %.1f / %.1f / %.1f W\n', mc.P90, mc.P50, mc.P10);
    fprintf('  P(meets %.0f W target)     : %.1f%%\n', ...
        cfg.target.P_elec, 100*mc.probMeetsTarget);
    disp(mc.sensitivity);
    figUncertainty(mc, cfg, figDir);
    figValidation(val, figDir);

    %% ================= PACKAGE AND REPORT ===============================
    results = struct('cfg', cfg, 'validation', val, 'geometry', geom, ...
                     'map', map, 'designPoint', dp, 'sizing', sz, ...
                     'powerCurve', pc, 'aep', aep, 'uncertainty', mc, ...
                     'runtime_s', toc(t0), 'timestamp', datetime('now'));

    save(fullfile(resDir,'turbineResults.mat'), 'results');
    writeReport(results, fullfile(resDir,'design_summary.txt'));
    writetable(sz.sensitivity, fullfile(resDir,'radius_sensitivity.csv'));
    writetable(mc.sensitivity, fullfile(resDir,'mc_sensitivity.csv'));
    writetable(table(pc.v(:), pc.P_elec(:), pc.Cp(:), pc.rpm(:), pc.pitch(:), pc.thrust(:), ...
        'VariableNames', {'v_mps','P_elec_W','Cp','rpm','pitch_deg','thrust_N'}), ...
        fullfile(resDir,'power_curve.csv'));

    banner(sprintf('COMPLETE in %.1f s - %d figures written', ...
        results.runtime_s, numel(dir(fullfile(figDir,'*.png')))));

end

%% ======================== FIGURE BUILDERS ===============================

function figBlade(geom, cfg, figDir)
    f = newFig([1100 420]);
    tl = tiledlayout(f,1,3,'TileSpacing','compact','Padding','compact');

    nexttile
    plot(geom.r/geom.R, 1000*geom.chordIdeal,'--','LineWidth',1.4); hold on
    plot(geom.r/geom.R, 1000*geom.chord,'-','LineWidth',2.2);
    xlabel('r / R'); ylabel('Chord (mm)'); grid on
    legend('Betz optimum','Manufacturable fit','Location','northeast');
    title('Chord distribution');

    nexttile
    plot(geom.r/geom.R, geom.twistIdeal,'--','LineWidth',1.4); hold on
    plot(geom.r/geom.R, geom.twist,'-','LineWidth',2.2);
    xlabel('r / R'); ylabel('Twist (deg)'); grid on
    legend('Betz optimum','Linear twist','Location','northeast');
    title('Twist distribution');

    nexttile
    plot(geom.r/geom.R, geom.solidity,'-','LineWidth',2.2);
    xlabel('r / R'); ylabel('Local solidity Bc/2\pir'); grid on
    title(sprintf('Local solidity (rotor \\sigma = %.3f)', geom.sigma));

    title(tl, sprintf('Blade planform  |  R = %.2f m, B = %d, \\lambda_{design} = %.1f', ...
        geom.R, geom.B, cfg.solver.lambda_design), 'FontWeight','bold');
    saveFig(f, figDir, '01_blade_planform');
end

function figMap(map, cfg, figDir)
    f = newFig([1150 470]);
    tl = tiledlayout(f,1,2,'TileSpacing','compact','Padding','compact');

    nexttile
    surf(map.Lambda, map.Pitch, map.Cp, 'EdgeColor','none'); hold on
    plot3(map.opt.lambda, map.opt.pitch, map.opt.Cp+0.005,'p', ...
        'MarkerSize',16,'MarkerFaceColor','w','MarkerEdgeColor','k');
    xlabel('Tip-speed ratio \lambda'); ylabel('Pitch \beta (deg)');
    zlabel('C_p'); title('Power coefficient surface');
    colormap(gca, turbo); shading interp; colorbar; view(-40,28); grid on

    nexttile
    lamPlot = map.lambda;
    showPitch = [-4 0 4 8 12];
    hold on
    for b = showPitch
        [~,j] = min(abs(map.pitch - b));
        plot(lamPlot, map.Cp(j,:), 'LineWidth', 1.9, ...
            'DisplayName', sprintf('\\beta = %+d°', map.pitch(j)));
    end
    yline(cfg.limits.betz,'k--','LineWidth',1.6, ...
        'Label','Betz limit 16/27','LabelHorizontalAlignment','left', ...
        'DisplayName','Betz limit');
    plot(map.opt.lambda, map.opt.Cp,'kp','MarkerSize',14, ...
        'MarkerFaceColor','y','DisplayName','Design point');
    xlabel('Tip-speed ratio \lambda'); ylabel('C_p');
    title('C_p - \lambda characteristic'); grid on
    ylim([0 0.65]); legend('Location','southoutside','NumColumns',3);

    title(tl,'Rotor performance map','FontWeight','bold');
    saveFig(f, figDir, '02_performance_map');
end

function figSpanwise(dp, geom, cfg, figDir)
    x = geom.r/geom.R;
    f = newFig([1150 720]);
    tl = tiledlayout(f,2,3,'TileSpacing','compact','Padding','compact');

    nexttile
    plot(x, dp.a,'LineWidth',2); hold on
    plot(x, dp.aprime,'LineWidth',2);
    yline(1/3,'k:','LineWidth',1.4,'Label','ideal a = 1/3');
    xlabel('r / R'); ylabel('Induction factor'); grid on
    legend('axial  a',"tangential  a'",'Location','best');
    title('Induction factors');

    nexttile
    plot(x, dp.alpha,'LineWidth',2); hold on
    yline(cfg.blade.alpha_stall,'r--','LineWidth',1.5,'Label','stall');
    yline(cfg.blade.alpha_design,'g--','LineWidth',1.5,'Label','design \alpha');
    xlabel('r / R'); ylabel('\alpha (deg)'); grid on
    title('Angle of attack');

    nexttile
    yyaxis left;  plot(x, dp.Cl,'LineWidth',2); ylabel('C_l')
    yyaxis right; plot(x, dp.Cl./dp.Cd,'LineWidth',2); ylabel('L/D')
    xlabel('r / R'); grid on; title('Section aerodynamics');

    nexttile
    plot(x, dp.dFt,'LineWidth',2); hold on
    plot(x, dp.dFn,'LineWidth',2);
    xlabel('r / R'); ylabel('Load per unit span (N/m)'); grid on
    legend('tangential (torque)','normal (thrust)','Location','northwest');
    title('Spanwise loading');

    nexttile
    torqueDens = geom.r .* dp.dFt;
    plot(x, torqueDens/max(torqueDens),'LineWidth',2); hold on
    area(x, torqueDens/max(torqueDens),'FaceAlpha',0.18,'EdgeColor','none');
    xlabel('r / R'); ylabel('Normalised dQ/dr'); grid on
    title(sprintf('Torque contribution (outer 30%% = %.0f%%)', ...
        100*sum(torqueDens(x>0.7).*geom.dr(x>0.7))/sum(torqueDens.*geom.dr)));

    nexttile
    plot(x, dp.cavMargin,'LineWidth',2); hold on
    yline(0,'r--','LineWidth',1.6,'Label','cavitation onset');
    xlabel('r / R'); ylabel('\sigma_{cav} + C_{p,min}'); grid on
    title(sprintf('Cavitation margin (min %.1f)', min(dp.cavMargin)));

    title(tl, sprintf(['Design point  |  U = %.1f m/s, \\lambda = %.1f, ' ...
        '%.0f rpm, P_{shaft} = %.0f W, C_p = %.3f'], ...
        dp.U, dp.lambda, dp.omega*60/(2*pi), dp.P, dp.Cp),'FontWeight','bold');
    saveFig(f, figDir, '03_spanwise_design_point');
end

function figPowerCurve(pc, cfg, figDir)
    f = newFig([1150 720]);
    tl = tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');

    nexttile
    hold on
    yl = [0 cfg.drivetrain.P_rated*1.15];
    shadeRegion([pc.v_cutin pc.v_rated], yl, [0.85 0.93 0.85]);
    shadeRegion([pc.v_rated pc.v_cutout], yl, [0.93 0.90 0.82]);
    plot(pc.v, pc.P_elec,'LineWidth',2.6,'Color',[0 0.35 0.7]);
    yline(cfg.drivetrain.P_rated,'k--','LineWidth',1.5,'Label','rated');
    yline(cfg.target.P_elec,'m:','LineWidth',1.8,'Label','200 W target');
    xline(pc.v_rated,'k-.','LineWidth',1.2, ...
        'Label',sprintf('v_{rated} = %.2f',pc.v_rated));
    xlabel('Flow velocity (m/s)'); ylabel('Electrical power (W)');
    title('Power curve'); grid on; ylim(yl);

    nexttile
    plot(pc.v, pc.Cp,'LineWidth',2.4); hold on
    yline(cfg.limits.betz,'k--','LineWidth',1.4,'Label','Betz');
    xlabel('Flow velocity (m/s)'); ylabel('C_p'); grid on
    title('Operating C_p (peak tracking, then shed by pitch)');
    ylim([0 0.65]);

    nexttile
    yyaxis left;  plot(pc.v, pc.rpm,'LineWidth',2.4); ylabel('Rotor speed (rpm)')
    yyaxis right; plot(pc.v, pc.pitch,'LineWidth',2.4); ylabel('Pitch \beta (deg)')
    xlabel('Flow velocity (m/s)'); grid on; title('Control schedule');

    nexttile
    plot(pc.v, pc.thrust,'LineWidth',2.4); hold on
    [tmax, it] = max(pc.thrust);
    plot(pc.v(it), tmax,'ro','MarkerFaceColor','r');
    text(pc.v(it), tmax, sprintf('  max %.0f N', tmax),'VerticalAlignment','top');
    xlabel('Flow velocity (m/s)'); ylabel('Rotor thrust (N)'); grid on
    title('Thrust - sizes the mooring and tower');

    title(tl,'Controlled power curve and load envelope','FontWeight','bold');
    saveFig(f, figDir, '04_power_curve');
end

function figAEP(pc, aep, cfg, figDir)
    f = newFig([1150 470]);
    tl = tiledlayout(f,1,2,'TileSpacing','compact','Padding','compact');

    nexttile
    yyaxis left
    area(aep.v, aep.pdf,'FaceAlpha',0.35,'EdgeColor','none'); hold on
    plot(aep.v, aep.pdf,'LineWidth',2);
    ylabel('Probability density (s/m)');
    yyaxis right
    plot(pc.v, pc.P_elec,'LineWidth',2.4); ylabel('Power (W)');
    xlabel('Flow velocity (m/s)'); grid on
    title(sprintf('Site resource (Weibull k=%.2f, c=%.2f) vs power curve', ...
        cfg.site.weibull_k, cfg.site.weibull_c));

    nexttile
    area(aep.v, aep.energyDensity,'FaceAlpha',0.5,'EdgeColor','none'); hold on
    plot(aep.v, aep.energyDensity,'LineWidth',2.2);
    xline(aep.v_mean,'k--','LineWidth',1.4,'Label','mean v');
    xlabel('Flow velocity (m/s)'); ylabel('Normalised energy contribution');
    grid on
    title(sprintf('Where the %.0f kWh/yr comes from  (CF = %.1f%%)', ...
        aep.kWh_year, 100*aep.capacityFactor));

    title(tl,'Annual energy production','FontWeight','bold');
    saveFig(f, figDir, '05_annual_energy');
end

function figUncertainty(mc, cfg, figDir)
    f = newFig([1150 470]);
    tl = tiledlayout(f,1,3,'TileSpacing','compact','Padding','compact');

    nexttile
    histogram(mc.P, 30,'FaceAlpha',0.65,'EdgeColor','none'); hold on
    xline(mc.P90,'r-','LineWidth',2,'Label','P90');
    xline(mc.P50,'k-','LineWidth',2,'Label','P50');
    xline(cfg.target.P_elec,'m--','LineWidth',2,'Label','target');
    xlabel('Electrical power (W)'); ylabel('Count'); grid on
    title(sprintf('%d-trial distribution', mc.nSamples));

    nexttile
    Ps = sort(mc.P);
    exceed = 1 - ((1:numel(Ps))'-0.5)/numel(Ps);
    plot(Ps, 100*exceed,'LineWidth',2.4); hold on
    yline(90,'r--','LineWidth',1.4); yline(50,'k--','LineWidth',1.4);
    xline(cfg.target.P_elec,'m--','LineWidth',1.8);
    xlabel('Electrical power (W)'); ylabel('Probability of exceedance (%)');
    grid on; title('Exceedance curve');

    nexttile
    % The category ORDER is reversed so the strongest driver plots at the
    % top; the data itself must stay aligned with the label array, not be
    % flipped alongside it.
    rhoS = mc.sensitivity.SpearmanRho;
    barh(categorical(mc.sensitivity.Input, flip(mc.sensitivity.Input)), rhoS);
    xlabel('Spearman rank correlation with output power'); grid on
    title('Sensitivity ranking');

    title(tl, sprintf(['Uncertainty propagation  |  P50 = %.0f W, P90 = %.0f W, ' ...
        'P(meet target) = %.0f%%'], mc.P50, mc.P90, 100*mc.probMeetsTarget), ...
        'FontWeight','bold');
    saveFig(f, figDir, '06_uncertainty');
end

function figValidation(val, figDir)
    f = newFig([1000 420]);
    tl = tiledlayout(f,1,2,'TileSpacing','compact','Padding','compact');

    nexttile
    semilogx(val.test3.meshes, val.test3.Cp,'o-','LineWidth',2.2, ...
        'MarkerFaceColor','w','MarkerSize',8); hold on
    yline(val.test3.Cp_exact,'r--','LineWidth',1.8, ...
        'Label','Richardson extrapolated');
    xlabel('Number of blade elements'); ylabel('C_p'); grid on
    title(sprintf('Grid convergence (observed order p = %.2f)', val.test3.order));

    nexttile
    names = {'Betz bound','Ideal rotor','Grid conv.','Momentum'};
    pass  = [val.test1.passed val.test2.passed val.test3.passed val.test4.passed];
    b = barh(categorical(names, flip(names)), double(pass));
    b.FaceColor = 'flat';
    cData = repmat([0.80 0.25 0.20], numel(names), 1);   % red = fail
    cData(pass,:) = repmat([0.20 0.65 0.30], nnz(pass), 1); % green = pass
    b.CData = cData;
    xlim([0 1.2]); set(gca,'XTick',[0 1],'XTickLabel',{'FAIL','PASS'});
    grid on; title('Verification suite');

    title(tl,'Solver verification','FontWeight','bold');
    saveFig(f, figDir, '07_verification');
end

%% ======================== SMALL HELPERS ================================

function f = newFig(sz)
    f = figure('Visible','off','Color','w','Position',[100 100 sz]);
    % R2025a picks up the OS appearance, which in a headless -batch session
    % renders dark axes on a white page. Pin the light theme so exported
    % figures are print-ready regardless of the machine they were built on.
    try, theme(f, 'light'); catch, end
    set(f,'DefaultAxesFontSize',11,'DefaultAxesLineWidth',0.9, ...
          'DefaultAxesBox','on','DefaultTextFontSize',11);
end

function saveFig(f, figDir, name)
    exportgraphics(f, fullfile(figDir, [name '.png']), 'Resolution', 200);
    exportgraphics(f, fullfile(figDir, [name '.pdf']), 'ContentType','vector');
    close(f);
    fprintf('  [figure] %s\n', name);
end

function shadeRegion(xr, yl, col)
    patch([xr(1) xr(2) xr(2) xr(1)], [yl(1) yl(1) yl(2) yl(2)], col, ...
        'EdgeColor','none','HandleVisibility','off');
end

function banner(msg)
    fprintf('\n%s\n%s\n%s\n', repmat('=',1,72), msg, repmat('=',1,72));
end

function reportTest(t, detail)
    fprintf('  [%s] %-32s %s\n', ternary(t.passed,'PASS','FAIL'), t.name, detail);
end

function out = ternary(cond, a, b)
    if cond, out = a; else, out = b; end
end

function writeReport(R, path)
    fid = fopen(path,'w');
    c = onCleanup(@() fclose(fid));
    p = @(varargin) fprintf(fid, varargin{:});

    p('PORTABLE HYDROKINETIC TURBINE - DESIGN SUMMARY\n');
    p('Generated %s by runTurbineStudy.m\n', ...
        char(string(R.timestamp, 'yyyy-MM-dd HH:mm')));
    p('%s\n\n', repmat('-',1,64));

    p('VERIFICATION\n');
    p('  Betz bound respected        : %s (Cp_max = %.4f)\n', ...
        yn(R.validation.test1.passed), R.validation.test1.Cp_max);
    p('  Ideal-rotor limit recovered : %s (Cp = %.4f, %.2f%% error)\n', ...
        yn(R.validation.test2.passed), R.validation.test2.Cp_ideal, ...
        100*R.validation.test2.Cp_error);
    p('  Grid convergence            : %s (order %.2f, err %.3f%%)\n', ...
        yn(R.validation.test3.passed), R.validation.test3.order, ...
        100*R.validation.test3.err_atProd);
    p('  Momentum closure            : %s (residual %.2e)\n\n', ...
        yn(R.validation.test4.passed), R.validation.test4.residual);

    p('ROTOR\n');
    p('  Radius / diameter           : %.3f m / %.3f m\n', R.geometry.R, 2*R.geometry.R);
    p('  Blades                      : %d\n', R.geometry.B);
    p('  Solidity                    : %.4f\n', R.geometry.sigma);
    p('  Root/tip chord              : %.1f / %.1f mm\n', ...
        1000*R.geometry.chord(1), 1000*R.geometry.chord(end));
    p('  Root/tip twist              : %.1f / %.1f deg\n\n', ...
        R.geometry.twist(1), R.geometry.twist(end));

    p('PERFORMANCE\n');
    p('  Peak Cp                     : %.4f (%.1f%% of Betz)\n', ...
        R.map.opt.Cp, 100*R.map.opt.betzFraction);
    p('  Optimal lambda / pitch      : %.2f / %.1f deg\n', ...
        R.map.opt.lambda, R.map.opt.pitch);
    p('  Thrust coefficient          : %.4f\n', R.map.opt.Ct);
    p('  Design-point shaft power    : %.1f W at %.2f m/s\n', ...
        R.designPoint.P, R.designPoint.U);
    p('  Design-point rotor speed    : %.1f rpm\n', ...
        R.designPoint.omega*60/(2*pi));
    p('  Min cavitation margin       : %.2f\n\n', min(R.designPoint.cavMargin));

    p('SIZING vs 200 W TARGET\n');
    p('  Radius required             : %.3f m\n', R.sizing.R_required);
    p('  Radius as built             : %.3f m\n', R.sizing.R_asBuilt);
    p('  Power at design point       : %.1f W (%+.1f%% margin)\n', ...
        R.sizing.P_atDesign, 100*R.sizing.margin);
    p('  Estimated mass              : %.1f kg vs %.0f kg budget -> %s\n\n', ...
        R.sizing.totalMass, R.sizing.massBudget, yn(R.sizing.portable));

    p('POWER CURVE\n');
    p('  Cut-in / rated / cut-out    : %.2f / %.2f / %.2f m/s\n', ...
        R.powerCurve.v_cutin, R.powerCurve.v_rated, R.powerCurve.v_cutout);
    p('  Peak electrical power       : %.1f W\n', max(R.powerCurve.P_elec));
    p('  Max thrust (mooring load)   : %.1f N\n\n', max(R.powerCurve.thrust));

    p('ANNUAL ENERGY\n');
    p('  Site mean velocity          : %.2f m/s\n', R.aep.v_mean);
    p('  Time-average power          : %.1f W\n', R.aep.P_expected);
    p('  Annual energy               : %.1f kWh/yr\n', R.aep.kWh_year);
    p('  Capacity factor             : %.1f%%\n\n', 100*R.aep.capacityFactor);

    p('UNCERTAINTY (%d Monte Carlo trials, seed %d)\n', ...
        R.uncertainty.nSamples, R.uncertainty.seed);
    p('  Mean power                  : %.1f W (CoV %.1f%%)\n', ...
        R.uncertainty.mean, 100*R.uncertainty.cov);
    p('  P90 / P50 / P10             : %.1f / %.1f / %.1f W\n', ...
        R.uncertainty.P90, R.uncertainty.P50, R.uncertainty.P10);
    p('  P(meets 200 W target)       : %.1f%%\n', ...
        100*R.uncertainty.probMeetsTarget);
    p('  Dominant sensitivity        : %s (rho = %+.2f)\n\n', ...
        R.uncertainty.sensitivity.Input{1}, ...
        R.uncertainty.sensitivity.SpearmanRho(1));

    p('Total runtime %.1f s\n', R.runtime_s);
end

function s = yn(tf)
    if tf, s = 'YES'; else, s = 'NO'; end
end
