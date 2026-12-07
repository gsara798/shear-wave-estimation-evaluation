function basic_signal_quality_scatter_plots(T,C,root)
%BASIC_SIGNAL_QUALITY_SCATTER_PLOTS Descriptive mask diagnostics by frequency/ROI.
% ROI membership is evaluated independently: overlapping ROIs are allowed.
% No significance tests: nearby patches overlap and are not independent.
T=T(T.estimator=="adaptive_req"&T.sws_valid&ismember(T.retained,[0 1]),:);
if isempty(T),return;end
out=fullfile(root,"mask_diagnostics");mkdir(out);
theme=reqml.viz.figureTheme(FontSizePt=10,ResolutionDPI=300);
names=[string(C.roi_names(:));"full_fov"];bounds=[double(C.roi_bounds_mm);-Inf Inf -Inf Inf];
safe=string(matlab.lang.makeUniqueStrings(matlab.lang.makeValidName(cellstr(names))));
metrics=["harmonic_snr_db","complex_repeatability_db","amplitude_rms_um"];
labels=["Harmonic signal-to-residual ratio [dB]","Complex repeatability [dB]","Patch harmonic RMS amplitude [um]"];
combos=unique(T(:,["M","step_pixels"]),"rows","stable");
counts=table();interfaces=table();
for k=1:height(combos)
    M=combos.M(k);step=combos.step_pixels(k);
    U=T(T.M==M&T.step_pixels==step,:);
    suffix="_M"+replace(string(M),".","p")+"_step"+string(step);
    for r=1:numel(names)
        b=bounds(r,:);
        R=U(U.x_mm>=b(1)&U.x_mm<=b(2)&U.z_mm>=b(3)&U.z_mm<=b(4),:);
        if isempty(R),continue;end
        roiDir=fullfile(out,safe(r)+suffix);mkdir(roiDir);
        freq=unique(R.frequency_hz);
        % Frequency-stratified distributions, grouped on a single axis.
        for m=1:2
            boxDistributions(R,metrics(m),labels(m),C,theme,fullfile(roiDir,"box_"+metrics(m)));
        end
        for hz=freq(:)'
            W=R(R.frequency_hz==hz,:);
            dest=fullfile(roiDir,sprintf("%gHz",hz));mkdir(dest);
            scored=W.scoreable==1&isfinite(W.risk);
            for m=1:numel(metrics)
                finite=isfinite(W.(metrics(m)));
                A=W(scored&finite,:);
                for g=[1 0]
                    u=W.retained==g;v=u&finite;s=u&finite&scored;
                    counts=[counts;table(names(r),hz,M,step,metrics(m),groupName(g),nnz(u),nnz(v),nnz(s), ...
                        nnz(u&~scored),'VariableNames',["roi","frequency_hz","M","step_pixels","metric","group", ...
                        "n_original_valid","n_finite_metric","n_scatter","n_not_scoreable"])]; %#ok<AGROW>
                end
                if isempty(A),continue;end
                makeScatter(A,A.(metrics(m)),A.risk,labels(m),"Predicted risk", ...
                    C,theme,fullfile(dest,"risk_vs_"+metrics(m)),true,false);
            end
            if C.signal_quality.interface_type=="none",continue;end
            % Signed physical distance is computed from external geometry.
            % A center within one nominal Hann radius has crossing support.
            hasD=isfinite(W.interface_signed_distance_mm)&isfinite(W.nominal_req_interface_crosses);
            A=W(hasD&isfinite(W.harmonic_snr_db),:);
            if ~isempty(A)
                makeScatter(A,A.interface_signed_distance_mm,A.harmonic_snr_db, ...
                    distanceLabel(C),"Harmonic signal-to-residual ratio [dB]",C,theme, ...
                    fullfile(dest,"harmonic_snr_vs_interface_distance"),false,true);
            end
            A=W(hasD&scored,:);
            if ~isempty(A)
                makeScatter(A,A.interface_signed_distance_mm,A.risk, ...
                    distanceLabel(C),"Predicted risk",C,theme, ...
                    fullfile(dest,"risk_vs_interface_distance"),true,true);
            end
            for crossing=[0 1]
                for g=[1 0]
                    A=W(hasD&W.nominal_req_interface_crosses==crossing&W.retained==g,:);
                    snr=A.harmonic_snr_db;snr=snr(isfinite(snr));
                    rr=A.risk(A.scoreable==1&isfinite(A.risk));
                    interfaces=[interfaces;table(names(r),hz,M,step,logical(crossing),groupName(g), ...
                        height(A),numel(snr),finiteMedian(snr),numel(rr),finiteMedian(rr), ...
                        'VariableNames',["roi","frequency_hz","M","step_pixels","crosses_nominal_req_interface", ...
                        "group","n_centers","n_finite_snr","median_harmonic_snr_db","n_scoreable_risk","median_risk"])]; %#ok<AGROW>
                end
            end
        end
    end
end
if ~isempty(counts),writetable(counts,fullfile(out,"diagnostic_counts.csv"));end
if ~isempty(interfaces),writetable(interfaces,fullfile(out,"interface_group_statistics.csv"));end
end

function makeScatter(T,x,y,xlabelText,ylabelText,C,theme,base,isRisk,isDistance)
fig=figure("Visible","off","Color","w","Position",[100 100 690 480]);
guard=onCleanup(@()close(fig)); %#ok<NASGU>
ax=axes(fig);hold(ax,"on");
colors=[theme.rgb.teal.main;theme.rgb.orange.main];
for k=1:2
    g=2-k;use=T.retained==g;
    if ~any(use),continue;end
    if isDistance
        % Circles: support stays on one side. Diamonds: support crosses.
        for cross=[0 1]
            u=use&T.nominal_req_interface_crosses==cross;
            if ~any(u),continue;end
            marker="o";label="no crossing";
            if cross==1,marker="d";label="crossing";end
            plotPoints(ax,x(u),y(u),g,colors(k,:),marker, ...
                groupName(g)+" / "+label+" (n="+string(nnz(u))+")");
        end
    else
        plotPoints(ax,x(use),y(use),g,colors(k,:),"o",groupName(g)+" (n="+string(nnz(use))+")");
    end
end
if isRisk
    cutoff=unique(T.mask_cutoff(isfinite(T.mask_cutoff)));
    assert(isscalar(cutoff),"Expected a single saved mask cutoff.");
    yline(ax,cutoff,"--","Color",[.25 .25 .25],"HandleVisibility","off");
    ylim(ax,[0 1]);
end
if isDistance
    radius=unique(T.nominal_req_support_radius_mm);
    assert(isscalar(radius)&&isfinite(radius)&&radius>0);
    xline(ax,0,"-","Color",[.25 .25 .25],"HandleVisibility","off");
    xline(ax,-radius,":","Color",[.35 .35 .35],"HandleVisibility","off");
    xline(ax,radius,":","Color",[.35 .35 .35],"HandleVisibility","off");
end
xlabel(ax,xlabelText);ylabel(ax,ylabelText);box(ax,"on");grid(ax,"on");
legend(ax,"Location","best","Interpreter","none");
reqml.viz.applyFigureStyle(fig,theme);
basic_signal_quality_export(fig,base,C.formats,"vector");
end

function plotPoints(ax,x,y,g,c,marker,label)
% Open rejected markers distinguish groups even in grayscale.
if g==1,face=c;else,face="none";end
scatter(ax,x,y,17,"Marker",marker,"MarkerFaceColor",face,"MarkerEdgeColor",c, ...
    "LineWidth",.7,"DisplayName",label);
end

function boxDistributions(T,field,label,C,theme,base)
if ~any(isfinite(T.(field))),return;end
freq=unique(T.frequency_hz);
fig=figure("Visible","off","Color","w","Position",[100 100 760 490]);
guard=onCleanup(@()close(fig)); %#ok<NASGU>
ax=axes(fig);hold(ax,"on");colors=[theme.rgb.teal.main;theme.rgb.orange.main];
ticks=strings(numel(freq),1);shown=false(2,1);
for j=1:numel(freq)
    n=zeros(1,2);
    for k=1:2
        g=2-k;
        v=T.(field)(T.frequency_hz==freq(j)&T.retained==g);
        v=v(isfinite(v));n(k)=numel(v);
        if isempty(v),continue;end
        pos=j+(2*k-3)*.19;
        b=boxchart(ax,repmat(pos,numel(v),1),v,"BoxWidth",.32, ...
            "BoxFaceColor",colors(k,:),"MarkerColor",colors(k,:),"MarkerStyle",".", ...
            "DisplayName",groupName(g));
        if shown(k),b.HandleVisibility="off";else,shown(k)=true;end
    end
    ticks(j)=string(freq(j))+" Hz (n="+string(n(1))+"/"+string(n(2))+")";
end
xticks(ax,1:numel(freq));xticklabels(ax,ticks);xtickangle(ax,25);xlim(ax,[.5,numel(freq)+.5]);
xlabel(ax,"Frequency [Hz]; n = retained / rejected valid");ylabel(ax,label);
box(ax,"on");legend(ax,"Location","best","Interpreter","none");
reqml.viz.applyFigureStyle(fig,theme);
basic_signal_quality_export(fig,base,C.formats,"vector");
end
function s=groupName(g)
if g==1,s="retained";else,s="rejected valid";end
end
function s=distanceLabel(C)
if C.signal_quality.interface_type=="circle"
    s="Signed distance to interface [mm] (negative inside)";
else
    s="Signed perpendicular distance to interface [mm]";
end
end
function v=finiteMedian(x)
if isempty(x),v=NaN;else,v=median(x);end
end
