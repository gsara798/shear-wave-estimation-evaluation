function F=run_paper_experimental_final_figures(reports,o)
%RUN_PAPER_EXPERIMENTAL_FINAL_FIGURES Frequency curves and mechanical comparison.
% Reads the explicitly selected four ROI CSVs (e.g. Pexp.Reports).
% Uses the fixed rounded published REQ bands; never loads models or estimates.
% Native ROI summaries and common-unmasked summaries are kept separate.
arguments
    reports table
    o.OutputRoot (1,1) string = fullfile(getenv("HOME"),"local","adaptive-req-paper","data","experimental","paper_figures")
    o.CodeRoot (1,1) string = ""
    o.Formats (1,:) string = ["png","pdf"]
    o.Visible (1,1) logical = false
    o.IncludeIntermediate (1,1) logical = true
    % Export only the compact all-method manuscript candidates and tables.
    o.PaperOnly (1,1) logical = false
    % Separation as a fraction of the frequency figure width.
    o.GroupGap double = [] % shared theme unless specified
end
cases=paper_experimental_cases();
ids=cases.case_id';
% Manuscript terminology and traceable acquisition IDs.
configuration=table(cases.case_id,cases.configuration,cases.configuration+" field configuration", ...
    cases.date_folder,cases.experiment_folder, ...
    'VariableNames',["case_id","configuration_short","configuration_label","date_folder","experiment_folder"]);
registry=basic_estimation_estimators();
if ~o.IncludeIntermediate,registry(registry.name=="req_intermediate",:)=[];end
methods=registry.name';labels=registry.label';nMethods=numel(methods);
freq=(300:100:600)';
assert(all(ismember(["case_id","roi_csv"],string(reports.Properties.VariableNames))));
assert(height(reports)==4&&all(ismember(ids,string(reports.case_id)))&&numel(unique(reports.case_id))==4, ...
    "Supply exactly the four paper ROI reports.");
assert(~isempty(o.Formats)&&all(ismember(o.Formats,["png","pdf"])));
old=path;guard=onCleanup(@()path(old)); %#ok<NASGU>
codeRoot=o.CodeRoot;
if codeRoot==""
    cfg=paper_experimental_config(IncludeIntermediate=o.IncludeIntermediate);
    codeRoot=cfg.code_root;
end
assert(isfolder(fullfile(codeRoot,"src")),"Published REQ-ML src directory missing.");
addpath(fullfile(codeRoot,"src"),"-begin");
theme=reqml.viz.figureTheme(FontSizePt=8,ResolutionDPI=300);
B=paper_mechanical_bands();
parts=cell(4,1);
for k=1:4
    file=string(reports.roi_csv(string(reports.case_id)==ids(k)));
    expectedPath=filesep+fullfile(cases.date_folder(k),cases.experiment_folder(k), ...
        "analysis","not_filtered","multi_roi_reports")+filesep;
    assert(isfile(file)&&contains(file,expectedPath), ...
        "Expected saved unfiltered ROI report for %s (not a superseded acquisition): %s",ids(k),file);
    paper_experimental_validate_roi_signature(file,registry,freq);
    T=readtable(file,TextType="string");
    T=T(T.M==2&T.step_pixels==2&ismember(T.frequency_hz,freq),:);
    rois=cases.roi_names{k}';coords=cases.roi_bounds_mm{k};
    % The common-unmasked statistics depend on the original estimator set.
    % Do not silently drop methods from a report generated on shared support.
    assert(isequal(sort(unique(T.estimator)),sort(methods(:))), ...
        "Estimator set differs for %s. Re-run the matching paper ROI analysis.",ids(k));
    T=T(ismember(T.roi,[rois,"full_fov"])&ismember(T.estimator,methods),:);
    key=["frequency_hz","estimator","roi"];
    expected=numel(freq)*nMethods*(numel(rois)+1);
    assert(height(T)==expected&&height(unique(T(:,key)))==expected,"Incomplete or duplicate report: %s",ids(k));
    for j=1:2
        v=table2array(T(T.roi==rois(j),["xmin_mm","xmax_mm","zmin_mm","zmax_mm"]));
        assert(all(abs(v-coords(j,:))<1e-9,"all"),"ROI bounds changed: %s",ids(k));
    end
    T.case_id=repmat(ids(k),height(T),1);
    T.source_csv=repmat(file,height(T),1);
    parts{k}=T;
end
A=vertcat(parts{:});
T=innerjoin(A(A.roi~="full_fov",:),B,Keys=["case_id","roi","frequency_hz"]);
assert(height(T)==height(A(A.roi~="full_fov",:))&& ...
    height(unique(T(:,["case_id","roi","frequency_hz","estimator"])))==height(T),"Reference join is incomplete.");
T.distance_to_band_m_s=bandDistance(T.mean_sws_m_s,T.band_min_m_s,T.band_max_m_s);
T.common_distance_to_band_m_s=bandDistance(T.common_mean_sws_m_s,T.band_min_m_s,T.band_max_m_s);
T.common_distance_to_band_m_s(T.estimator=="adaptive_req_masked")=NaN;
% Preserve empty ROI means as NaN, including fully rejected frequencies.
[g,S]=findgroups(T(:,["case_id","roi","estimator"]));
S.n_frequencies=splitapply(@numel,T.frequency_hz,g);
for field=["mean_sws_m_s","sd_sws_m_s","cv_pct","distance_to_band_m_s", ...
        "common_distance_to_band_m_s","common_cv_pct","coverage_pct"]
    S.("mean_"+field)=splitapply(@finiteMean,T.(field),g);
    S.("n_finite_"+field)=splitapply(@(x)nnz(isfinite(x)),T.(field),g);
end
S.sd_across_frequency_m_s=splitapply(@finiteSD,T.mean_sws_m_s,g);
S.is_approximate_reference=true(height(S),1);
S.reference_scope=repmat("original_REQ_phantom_reference",height(S),1);
S.reference_scope(S.case_id=="inc_dact")="nominal_formulation_reference_other_batch";
% Matched-frequency comparison of native adaptive and masked ROI means.
U=T(T.estimator=="adaptive_req",["case_id","roi","frequency_hz","distance_to_band_m_s"]);
U=renamevars(U,"distance_to_band_m_s","before_distance_m_s");
V=T(T.estimator=="adaptive_req_masked",["case_id","roi","frequency_hz","distance_to_band_m_s","coverage_pct"]);
V=renamevars(V,"distance_to_band_m_s","after_distance_m_s");
Q=innerjoin(U,V,Keys=["case_id","roi","frequency_hz"]);
Q.paired=isfinite(Q.before_distance_m_s)&isfinite(Q.after_distance_m_s);
Q.before_distance_m_s(~Q.paired)=NaN;Q.after_distance_m_s(~Q.paired)=NaN;
[h,P]=findgroups(Q(:,["case_id","roi"]));
P.n_paired_frequencies=splitapply(@nnz,Q.paired,h);
P.mean_before_distance_m_s=splitapply(@finiteMean,Q.before_distance_m_s,h);
P.mean_after_distance_m_s=splitapply(@finiteMean,Q.after_distance_m_s,h);
P.mean_coverage_pct=splitapply(@finiteMean,Q.coverage_pct,h);
out=fullfile(o.OutputRoot,string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));
mkdir(out);
writetable(B,fullfile(out,"mechanical_reference_bands.csv"));
writetable(reports,fullfile(out,"source_reports.csv"));
writetable(configuration,fullfile(out,"excitation_configurations.csv"));
writetable(T,fullfile(out,"roi_mechanical_by_frequency.csv"));
writetable(S,fullfile(out,"roi_mechanical_summary.csv"));
W=paper_experimental_performance_table(S,cases,methods);
writetable(W,fullfile(out,"experimental_performance_table.csv"));
writetable(P,fullfile(out,"adaptive_paired_frequency_summary.csv"));
writetable(A(A.roi=="full_fov",:),fullfile(out,"full_fov_statistics.csv"));
% Equal axes for all before/after material plots; never clip spatial SD.
yr=[T.mean_sws_m_s;T.mean_sws_m_s-T.sd_sws_m_s;T.mean_sws_m_s+T.sd_sws_m_s; ...
    T.band_min_m_s;T.band_max_m_s];
yr=yr(isfinite(yr));lim=[floor(2*min(yr))/2,ceil(2*max(yr))/2];
if lim(2)<=lim(1),lim(2)=lim(1)+1;end
colors=basic_estimation_palette(methods,theme);
% Same limits, shared legend and identical ROI statistics in both variants.
paths=paper_experimental_frequency_panel(T,B,cases,registry,lim,theme,o,out);
writetable(paths,fullfile(out,"frequency_panel_files.csv"));
if ~o.PaperOnly
for method=["adaptive_req","adaptive_req_masked"]
    stage="before";if method=="adaptive_req_masked",stage="after";end
    f=newFig(theme,theme.figure.double_column_width_in,theme.figure.paper_panel_height_in,o.Visible);
    tl=tiledlayout(f,1,2,"TileSpacing","compact","Padding","compact");
    for k=1:2
        geom=["bilayer","inclusion"];geom=geom(k);
        ax=nexttile(tl);materialPanel(ax,T,B,geom,method,lim,theme,k==1);
        title(ax,upperFirst(geom),"FontWeight","normal");
    end
    finish(f,theme,o,fullfile(out,"sws_frequency_"+stage));
    for geom=["bilayer","inclusion"]
        f=newFig(theme,theme.figure.paper_two_panel_width_in,theme.figure.paper_panel_height_in,o.Visible);
        ax=axes(f,"Position",[.19 .18 .77 .77]);
        materialPanel(ax,T,B,geom,method,lim,theme,geom=="bilayer");
        finish(f,theme,o,fullfile(out,"sws_frequency_"+stage+"_"+geom));
    end
end
% Method comparison: each material and excitation has its own panel.
for geom=["bilayer","inclusion"]
    selected=cases(cases.geometry==geom,:);
    caseIDs=selected.case_id';rois=selected.roi_names{1}';
    f=newFig(theme,theme.figure.double_column_width_in,2*theme.figure.paper_row_height_in,o.Visible);
    tl=tiledlayout(f,2,2,"TileSpacing","compact","Padding","compact");
    for i=1:2
        for j=1:2
            ax=nexttile(tl);hold(ax,"on");
            R=T(T.case_id==caseIDs(i)&T.roi==rois(j),:);
            K=B(B.case_id==caseIDs(i)&B.roi==rois(j),:);
            c=theme.paper.material_background;if j==2,c=theme.paper.material_inclusion;end
            band(ax,K,c);
            hh=gobjects(1,nMethods);
            for m=1:nMethods
                W=sortrows(R(R.estimator==methods(m),:),"frequency_hz");
                style="-";mark="o";if methods(m)=="adaptive_req_masked",style="--";mark="s";end
                hh(m)=curve(ax,W,colors(m,:),style,mark);
            end
            axesStyle(ax,lim);
            exc=["Directional-like","Diffuse-like"];title(ax,exc(i)+" - "+paper_roi_label(rois(j)),"FontWeight","normal");
            if i==1&&j==1,legend(ax,hh,labels,"Location","best","Box","off","FontSize",6.5);end
        end
    end
    finish(f,theme,o,fullfile(out,"sws_frequency_comparison_"+geom));
end
% Compact manuscript alternative: preserve all ROI/frequency measurements
% of the two proposed methods; distinguish excitation by line/marker style.
f=newFig(theme,theme.figure.double_column_width_in,3.65,o.Visible);
tl=tiledlayout(f,2,2,"TileSpacing","compact","Padding","compact");
for i=1:2
    gg=["bilayer","inclusion"];geom=gg(i);
    selected=cases(cases.geometry==geom,:);caseIDs=selected.case_id';
    rois=selected.roi_names{1}';
    for j=1:2
        ax=nexttile(tl);hold(ax,"on");
        K=B(B.case_id==caseIDs(1)&B.roi==rois(j),:);
        K2=B(B.case_id==caseIDs(2)&B.roi==rois(j),:);
        K=sortrows(K,"frequency_hz");K2=sortrows(K2,"frequency_hz");
        assert(isequaln(K(:,["frequency_hz","band_min_m_s","band_max_m_s"]), ...
            K2(:,["frequency_hz","band_min_m_s","band_max_m_s"])),"Reference bands differ by configuration.");
        cc=theme.paper.material_background;if j==2,cc=theme.paper.material_inclusion;end
        band(ax,K,cc);
        h=gobjects(1,4);ll=strings(1,4);
        proposed=find(ismember(methods,["adaptive_req","adaptive_req_masked"]));
        for k=1:2
            for m=1:numel(proposed)
                idx=proposed(m);method=methods(idx);color=colors(idx,:);
                R=sortrows(T(T.case_id==caseIDs(k)&T.roi==rois(j)&T.estimator==method,:),"frequency_hz");
                st="-";mk="o";if k==2,st="--";mk="s";end
                p=(k-1)*2+m;h(p)=curve(ax,R,color,st,mk);
                ll(p)=labels(idx)+" ("+selected.configuration(k)+")";
            end
        end
        axesStyle(ax,lim);title(ax,upperFirst(geom)+" - "+paper_roi_label(rois(j)),"FontWeight","normal");
        xlabel(ax,"");if i==1,xticklabels(ax,[]);end
        if j==2,ylabel(ax,"");yticklabels(ax,[]);end
        if i==1&&j==1
            lg=legend(ax,h,ll,"NumColumns",2,"Orientation","horizontal","Box","off","FontSize",7);
            lg.Layout.Tile="north";
        end
    end
end
xlabel(tl,"Frequency (Hz)");
finish(f,theme,o,fullfile(out,"sws_frequency_adaptive_compact"));
% Whole available FoV coverage, distinct from native ROI band agreement.
f=newFig(theme,theme.figure.paper_two_panel_width_in,theme.figure.paper_panel_height_in,o.Visible);
ax=axes(f);hold(ax,"on");hh=gobjects(1,4);
for k=1:4
    R=sortrows(A(A.case_id==ids(k)&A.roi=="full_fov"&A.estimator=="adaptive_req_masked",:),"frequency_hz");
    cc=theme.paper.material_inclusion;if k>=3,cc=theme.paper.material_background;end
    st="-";mk="o";if mod(k,2)==0,st="--";mk="s";end
    hh(k)=plot(ax,R.frequency_hz,R.coverage_pct,"LineStyle",st,"Marker",mk,"Color",cc, ...
        "MarkerFaceColor",cc,"LineWidth",1.3,"MarkerSize",4);
end
axesStyle(ax,[0 100]);ylabel(ax,"Retained centers (%)");
yticks(ax,0:25:100);ytickformat(ax,"%.0f");
legend(ax,hh,["Inclusion directional-like","Inclusion diffuse-like","Bilayer directional-like","Bilayer diffuse-like"], ...
    "Location","best","Box","off","FontSize",7);
finish(f,theme,o,fullfile(out,"retention_full_fov"));
end % supplemental plots
F=struct("output_directory",out,"Bands",B,"ByFrequency",T,"Summary",S,"PairedFrequency",P, ...
    "Configurations",configuration,"PerformanceTable",W,"FrequencyPanels",paths);
disp(S(:,["case_id","roi","estimator","mean_distance_to_band_m_s","n_finite_distance_to_band_m_s","mean_cv_pct","mean_coverage_pct"]));
fprintf("Paper experimental figures: %s\n",out);
end
function d=bandDistance(x,lo,hi)
d=nan(size(x));ok=isfinite(x);d(ok)=max(0,max(lo(ok)-x(ok),x(ok)-hi(ok)));
end
function v=finiteMean(x)
x=x(isfinite(x));v=NaN;if ~isempty(x),v=mean(x);end
end
function v=finiteSD(x)
x=x(isfinite(x));v=NaN;if numel(x)>1,v=std(x,0);end
end
function s=upperFirst(s)
s=upper(extractBefore(s,2))+extractAfter(s,1);
end
function f=newFig(~,w,h,visible)
vis="off";if visible,vis="on";end
f=figure("Units","inches","Position",[1 1 w h],"Color","w","Visible",vis);
end
function band(ax,B,c)
B=sortrows(B,"frequency_hz");x=B.frequency_hz;
% Opaque pastel fill avoids transparency artifacts in vector PDF.
patch(ax,[x;flipud(x)],[B.band_min_m_s;flipud(B.band_max_m_s)], ...
    .16*c+.84*[1 1 1],"EdgeColor","none","HandleVisibility","off");
end
function h=curve(ax,R,c,style,mark)
h=plot(ax,R.frequency_hz,R.mean_sws_m_s,"LineStyle",style,"Marker",mark, ...
    "Color",c,"MarkerFaceColor",c,"MarkerSize",4,"LineWidth",1.3);
ok=isfinite(R.mean_sws_m_s)&isfinite(R.sd_sws_m_s);
errorbar(ax,R.frequency_hz(ok),R.mean_sws_m_s(ok),R.sd_sws_m_s(ok), ...
    "LineStyle","none","Color",c,"LineWidth",.8,"CapSize",4,"HandleVisibility","off");
end
function materialPanel(ax,T,B,geom,method,lim,t,showLegend)
hold(ax,"on");
cases=paper_experimental_cases();selected=cases(cases.geometry==geom,:);
ids=selected.case_id';rois=selected.roi_names{1}';
cc=[t.paper.material_background;t.paper.material_inclusion];
for j=1:2,band(ax,B(B.case_id==ids(1)&B.roi==rois(j),:),cc(j,:));end
hh=gobjects(1,4);ll=strings(1,4);
for j=1:2
    for k=1:2
        R=sortrows(T(T.case_id==ids(k)&T.roi==rois(j)&T.estimator==method,:),"frequency_hz");
        st="-";mk="o";exc="Directional-like";if k==2,st="--";mk="s";exc="Diffuse-like";end
        p=2*(j-1)+k;hh(p)=curve(ax,R,cc(j,:),st,mk);
        mat=["5%","10%"];ll(p)=mat(j)+" "+exc;
    end
end
axesStyle(ax,lim);
if showLegend,legend(ax,hh,ll,"Location","best","Box","off","NumColumns",1,"FontSize",7);end
end
function axesStyle(ax,lim)
xlabel(ax,"Frequency (Hz)");ylabel(ax,"SWS (m/s)");
xlim(ax,[280 620]);xticks(ax,300:100:600);ylim(ax,lim);box(ax,"on");grid(ax,"off");
% One decimal for every SWS tick (including integer values).
xtickformat(ax,"%.0f");ytickformat(ax,"%.1f");
end
function finish(f,t,o,stem)
reqml.viz.applyFigureStyle(f,t);
reqml.viz.exportFigure(f,stem,Formats=o.Formats,ResolutionDPI=300,PdfContentType="vector");
if ~o.Visible,close(f);end
end
