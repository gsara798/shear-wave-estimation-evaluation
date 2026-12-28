function S=run_paper_experimental_quantiles(o)
%RUN_PAPER_EXPERIMENTAL_QUANTILES Read pre-QM maps and compare q by ROI.
% No inference, mask, ground truth or acquisition changes. See README.
arguments
    o.DataRoot (1,1) string = fullfile(getenv("HOME"),"local","adaptive-req-paper","data","experimental","acquisitions")
    o.OutputRoot (1,1) string = ""
    o.CodeRoot (1,1) string = ""
    o.Mode (1,1) string {mustBeMember(o.Mode,["plan","run"])} = "plan"
    % Include angular distributions for the identical pre-mask centers.
    o.IncludeAngular (1,1) logical = false
    o.Visible (1,1) logical = false
    o.Formats (1,:) string = ["png","pdf"]
end
if o.OutputRoot=="",o.OutputRoot=fullfile(fileparts(o.DataRoot),"paper_figures");end
C=paper_experimental_config(CodeRoot=o.CodeRoot);
C.apply_quality_mask=false;
cases=paper_experimental_cases();
[geoms,configs]=paper_experimental_panel_order();
reg=basic_estimation_estimators();
reg=reg(reg.inference&(reg.field_type~=""|reg.name=="adaptive_req"),:);
J=table();
for k=1:height(cases)
    C.experiment_root=fullfile(o.DataRoot,cases.date_folder(k),cases.experiment_folder(k));
    jobs=basic_estimation_jobs(C);
    jobs=jobs(ismember(jobs.estimator,reg.name),:);
    jobs.case_id=repmat(cases.case_id(k),height(jobs),1);
    J=[J;jobs]; %#ok<AGROW>
end
J.ready=isfile(J.estimate_file)&isfile(J.sample_file)&isfile(J.manifest_file)&isfile(J.config_file);
S=struct("status","planned","Inventory",J);
fprintf("Saved REQ estimates and inputs ready: %d/%d\n",nnz(J.ready),height(J));
if ~all(J.ready),disp(J(~J.ready,["case_id","frequency_hz","estimator","estimate_file"]));end
if o.Mode=="plan",return;end
assert(all(J.ready),"Missing paper checkpoints or inputs. See inventory.");
assert(isscalar(C.M_values)&&~isempty(o.Formats)&&all(ismember(o.Formats,["png","pdf"])));
old=path;guard=onCleanup(@()path(old)); %#ok<NASGU>
addpath(fullfile(C.code_root,"src"),"-begin");
theme=reqml.viz.figureTheme(FontSizePt=8,ResolutionDPI=300);
T=table();angular=table();patches=table();
for g=geoms
    for cfg=configs
        c=cases(cases.geometry==g&cases.configuration==cfg,:);
        assert(height(c)==1,"Expected one case for each phantom and configuration.");
        C.experiment_root=fullfile(o.DataRoot,c.date_folder,c.experiment_folder);
        for hz=sort(C.frequencies(:)')
            jobs=J(J.case_id==c.case_id&J.frequency_hz==hz,:);
            maps=struct();
            for key=reg.name'
                j=jobs(jobs.estimator==key,:);
                assert(height(j)==1,"Expected one estimate per method and frequency.");
                R=basic_estimation_read_result(j,C);
                maps.(key)=struct("x_mm",R.x_mm,"z_mm",R.z_mm,"valid_mask",R.valid_mask);
                if key=="adaptive_req"
                    maps.(key).q_map=R.q_map;
                    if o.IncludeAngular
                        maps.(key).patch_examples=R.patch_examples;
                        maps.(key).patch_predictions=R.patch_predictions;
                    end
                else
                    maps.(key).metadata.fixed_quantile=R.metadata.fixed_quantile;
                end
                clear R
            end
            [Q,centers]=paper_experimental_quantile_stats(maps.adaptive_req,maps,c.roi_names{1},c.roi_bounds_mm{1});
            meta=c(:,["case_id","geometry","configuration"]);
            meta.frequency_hz=hz;meta.M=C.M_values;meta.step_pixels=C.step_pixels;
            labels=repmat(meta,height(Q),1);
            T=[T;[labels,Q]]; %#ok<AGROW>
            if o.IncludeAngular
                [U,V]=paper_experimental_angular_stats(maps.adaptive_req,Q,centers);
                angular=[angular;[labels,U]]; %#ok<AGROW>
                patches=[patches;[repmat(meta,height(V),1),V]]; %#ok<AGROW>
            end
        end
    end
end
% Match distributions by phantom, ROI and frequency, never by pixel index.
assert(numel(configs)==2);
D=T(T.configuration==configs(1),:);
F=T(T.configuration==configs(2),:);
keys=["geometry","roi","frequency_hz","M","step_pixels"];
assert(isequal(D(:,keys),F(:,keys)),"ROI ordering differs across configurations.");
P=D(:,keys);
P.case_1=D.case_id;P.case_2=F.case_id;
P.configuration_1=D.configuration;P.configuration_2=F.configuration;
P.median_1=D.q_median;P.median_2=F.q_median;
P.delta_median=P.median_2-P.median_1;
P.abs_delta_median=abs(P.delta_median);
out=fullfile(o.OutputRoot,"quantiles_"+string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));
assert(~isfolder(out)&&~isfile(out),"Choose a new output directory.");
mkdir(out);
writetable(T,fullfile(out,"quantiles_by_roi.csv"));
writetable(P,fullfile(out,"quantiles_by_configuration.csv"));
writetable(J,fullfile(out,"inputs.csv"));
if o.IncludeAngular
    % Same rows and ordering as T, including ROIs with zero valid centers.
    L=angular(angular.configuration==configs(1),:);
    H=angular(angular.configuration==configs(2),:);
    assert(isequal(L(:,keys),D(:,keys))&&isequal(H(:,keys),F(:,keys)));
    B=P;
    B.n_common_1=L.n_common;B.n_common_2=H.n_common;
    descriptors=paper_experimental_angular_descriptors();
    for name=descriptors
        a=L.(name+"_median");b=H.(name+"_median");
        B.(name+"_1")=a;B.(name+"_2")=b;
        B.("delta_"+name)=b-a;
    end
    writetable(angular,fullfile(out,"angular_by_roi.csv"));
    writetable(B,fullfile(out,"angular_by_configuration.csv"));
    writetable(patches,fullfile(out,"angular_patches.csv"));
    S.AngularByROI=angular;S.AngularByConfiguration=B;S.AngularPatches=patches;
    paper_experimental_angular_panel(angular,configs,theme,o,out);
end
drawPanels(T,reg,geoms,configs,theme,o,out);
S.status="completed";S.ByROI=T;S.ByConfiguration=P;S.output_directory=out;
fprintf("Experimental quantile comparison: %s\n",out);
end

function drawPanels(T,reg,geoms,configs,t,o,out)
panels=unique(T(:,["geometry","roi"]),"rows","stable");
freq=unique(T.frequency_hz);
colors=basic_estimation_palette(reg.name,t);
visible="off";if o.Visible,visible="on";end
f=figure("Color","w","Visible",visible,"Units","inches", ...
    "Position",[1 1 t.figure.double_column_width_in numel(configs)*t.figure.paper_row_height_in]);
tl=tiledlayout(f,numel(configs),height(panels),"TileSpacing","compact","Padding","compact");
ax=gobjects(numel(configs),height(panels));
cols=["q_directional","q_intermediate","q_diffuse","q_median"];
assert(isequal(reg.name',["req_directional","req_intermediate","req_diffuse","adaptive_req"]));
assert(isequal(unique(panels.geometry,"stable")',geoms));
for i=1:numel(configs)
    for j=1:height(panels)
        a=nexttile(tl);ax(i,j)=a;hold(a,"on");
        R=T(T.geometry==panels.geometry(j)&T.roi==panels.roi(j)&T.configuration==configs(i),:);
        assert(isequal(R.frequency_hz,freq));
        h=gobjects(1,height(reg));
        for m=1:height(reg)
            y=R.(cols(m));
            if reg.name(m)=="adaptive_req"
                h(m)=errorbar(a,freq,y,y-R.q25,R.q75-y,"-o","CapSize",4);
            else
                h(m)=plot(a,freq,y,"-o");
            end
            set(h(m),"Color",colors(m,:),"LineWidth",1,"MarkerSize",3);
        end
        set(a,"FontSize",8,"Box","on","XTick",freq);
        if i==1,title(a,{char(panels.geometry(j));char(paper_roi_label(panels.roi(j)))},"FontWeight","normal");end
        if j==1,ylabel(a,{char(configs(i));'Quantile'});end
        if i==numel(configs),xlabel(a,"Frequency (Hz)");end
        if i==1&&j==1
            labels=reg.label;labels(reg.name=="adaptive_req")="Adaptive REQ (median, IQR)";
            lg=legend(a,h,labels,"Orientation","horizontal","Box","off","FontSize",8);
            lg.Layout.Tile="north";
        end
    end
end
linkaxes(ax(:),"xy");
for k=1:numel(ax),ytickformat(ax(k),"%.2f");end
reqml.viz.exportFigure(f,fullfile(out,"experimental_quantiles"), ...
    Formats=o.Formats,ResolutionDPI=t.figure.resolution_dpi,PdfContentType="vector");
if ~o.Visible,close(f);end
end
