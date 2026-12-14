function P=run_inclusion_dact_pilot(o)
%RUN_INCLUSION_DACT_PILOT Compare recent dual-actuator inclusion with Feb RSWE.
% Read-only pilot. No inference, filtering, resizing or registration of data.
% Translate native DAct coordinates to the RSWE origin, then apply an optional
% extra rigid translation [dx dz] in mm. Crop by physical axes for display.
% The same translation is applied to B-mode, wavefield and ROI coordinates.
% This is a visual registration hypothesis, NOT proof of material equivalence.
arguments
    o.DataRoot (1,1) string = fullfile(getenv("HOME"),"local","adaptive-req-paper","data","experimental","acquisitions")
    o.DActRoot (1,1) string = ""
    o.DActProcessedRun (1,1) string = ""
    o.CodeRoot (1,1) string = fullfile(getenv("HOME"),"local","req-ml-paper")
    o.OutputRoot (1,1) string = fullfile(getenv("HOME"),"local","adaptive-req-paper","data","experimental","paper_figures")
    o.Frequency (1,1) double {mustBeMember(o.Frequency,[300 400 500 600])} = 400
    o.AdditionalShiftMm (1,2) double = [0 0]
    o.Mode (1,1) string {mustBeMember(o.Mode,["plan","run"])} = "run"
    o.Formats (1,:) string = ["png","pdf"]
end
assert(all(isfinite(o.AdditionalShiftMm)));
assert(~isempty(o.Formats)&&all(ismember(o.Formats,["png","pdf"])));
assert(o.DActProcessedRun==""||ismember(o.DActProcessedRun,["not_filtered","not_filtered_concat"]), ...
    "Use only unfiltered processed runs.");
refRoot=fullfile(o.DataRoot,"2026-02-19","2026Feb19_inc_rswe");
refFile=fullfile(refRoot,"processed","not_filtered",sprintf("%gHz",o.Frequency),"wavefield_sample.mat");
hz=sprintf("%gHz",o.Frequency);
% Locate the experiment locally rather than guessing its folder name.
% An explicit DActRoot overrides name discovery, not the no-filter contract.
root=o.DataRoot;if o.DActRoot~="",root=o.DActRoot;end
assert(isfolder(root),"Search root missing: %s",root);
files=dir(fullfile(root,"**","processed","not_filtered*",hz,"wavefield_sample.mat"));
candidates=table();
for i=1:numel(files)
    [runPath,~]=fileparts(string(files(i).folder));
    [processedPath,runName]=fileparts(runPath);
    [expRoot,~]=fileparts(processedPath);
    if ~ismember(runName,["not_filtered","not_filtered_concat"]),continue;end
    if o.DActProcessedRun~=""&&runName~=o.DActProcessedRun,continue;end
    if o.DActRoot~=""
        if expRoot~=o.DActRoot,continue;end
    else
        % Match inclusion and a dual-actuator token in the relative path.
        rel=lower(erase(expRoot,o.DataRoot));
        hasInc=~isempty(regexp(char(rel),'(^|[^a-z])(inc|inclusion)([^a-z]|$)','once'));
        hasDA=~isempty(regexp(char(rel),'(^|[^a-z])(dact|da|dual[_ -]?act(uator)?)([^a-z]|$)','once'));
        if ~(hasInc&&hasDA),continue;end
    end
    candidates=[candidates;table(expRoot,runName,fullfile(string(files(i).folder),string(files(i).name)), ...
        'VariableNames',["experiment_root","processed_run","sample_file"])]; %#ok<AGROW>
end
disp(candidates);
P=struct("status","planned","Candidates",candidates);
if o.Mode=="plan",return;end
if height(candidates)~=1
    fprintf("Expected one DAct sample; specify DActRoot and DActProcessedRun from the inventory.\n");
    P.status="select_candidate";return
end
assert(isfile(refFile),"Missing reference sample: %s",refFile);
old=path;guard=onCleanup(@()path(old)); %#ok<NASGU>
addpath(fullfile(o.CodeRoot,"src"),"-begin");
dactFile=candidates.sample_file(1);
R=loadPanel(refFile,o.Frequency);D=loadPanel(dactFile,o.Frequency);
% Align native B-mode origins. Optional shift is chosen only from geometry.
shift=[R.x(1)-D.x(1),R.z(1)-D.z(1)]+o.AdditionalShiftMm;
xl=[R.x(1) R.x(end)];zl=[R.z(1) R.z(end)];
roiNames=["background";"inclusion"];
roi=[26 31 10 15;16 21 21 26];
nativeRoi=roi-repmat([shift(1) shift(1) shift(2) shift(2)],2,1);
cropNative=[xl-shift(1),zl-shift(2)];
common=[xl zl];
dactExtent=[D.x(1)+shift(1),D.x(end)+shift(1),D.z(1)+shift(2),D.z(end)+shift(2)];
roiTable=table(roiNames,roi(:,1),roi(:,2),roi(:,3),roi(:,4), ...
    nativeRoi(:,1),nativeRoi(:,2),nativeRoi(:,3),nativeRoi(:,4), ...
    'VariableNames',["roi","xmin_mm","xmax_mm","zmin_mm","zmax_mm", ...
    "dact_native_xmin_mm","dact_native_xmax_mm","dact_native_zmin_mm","dact_native_zmax_mm"]);
roiTable.dact_bmode_covered=inside(nativeRoi,[D.x(1) D.x(end) D.z(1) D.z(end)]);
roiTable.dact_wavefield_covered=inside(nativeRoi,[D.wx(1) D.wx(end) D.wz(1) D.wz(end)]);
roiTable.rswe_wavefield_covered=inside(roi,[R.wx(1) R.wx(end) R.wz(1) R.wz(end)]);
disp(roiTable);
% Inventory all target frequencies and saved checkpoints, without loading models.
C=basic_estimation_settings("all");C.experiment_root=candidates.experiment_root(1);
C.processed_run=candidates.processed_run(1);C.frequencies=300:100:600;C.M_values=2;C.step_pixels=2;
runs=dir(fullfile(C.experiment_root,"estimates","*"));runs=runs([runs.isdir]);
runNames=string({runs.name});runNames=runNames(~ismember(runNames,[".",".."]));
if isempty(runNames),runNames=C.processed_run;end
inventory=table();
for run=runNames
    C.estimation_run=run;J=basic_estimation_jobs(C);
    Q=table(repmat(run,height(J),1),J.estimator,J.frequency_hz, ...
        isfile(J.sample_file),isfile(J.estimate_file),isfile(J.mask_file), ...
        'VariableNames',["estimation_run","estimator","frequency_hz","sample_exists","estimate_exists","mask_exists"]);
    inventory=[inventory;Q]; %#ok<AGROW>
end
disp(inventory);
out=fullfile(o.OutputRoot,"dact_pilot_"+string(o.Frequency)+"Hz_"+string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));
mkdir(out);writetable(roiTable,fullfile(out,"roi_coordinates.csv"));
writetable(inventory,fullfile(out,"checkpoint_inventory.csv"));writetable(candidates,fullfile(out,"candidate.csv"));
t=reqml.viz.figureTheme(FontSizePt=8,ResolutionDPI=300);
colors=[t.paper.material_background;t.paper.material_inclusion];
% First figure: native DAct with the proposed crop, RSWE and aligned DAct.
f=figure("Visible","off","Color","w","Units","inches","Position",[1 1 7.1 3.6]);
g=onCleanup(@()close(f)); %#ok<NASGU>
tl=tiledlayout(f,1,3,"TileSpacing","compact","Padding","compact");
ax=nexttile(tl);drawB(ax,D,[0 0],nativeRoi,colors,[D.x(1) D.x(end)],[D.z(1) D.z(end)]);
rect(ax,cropNative,[.9 .9 .9],"--");title(ax,"DAct native + crop","FontWeight","normal");
ax=nexttile(tl);drawB(ax,R,[0 0],roi,colors,xl,zl);title(ax,"RSWE reference","FontWeight","normal");
ax=nexttile(tl);drawB(ax,D,shift,roi,colors,xl,zl);title(ax,"DAct translated / cropped","FontWeight","normal");
export(f,t,o,fullfile(out,"bmode_alignment"));
% Second figure: identical x/z limits, with unfiltered real harmonic fields.
f2=figure("Visible","off","Color","w","Units","inches","Position",[1 1 7.1 5.1]);
g2=onCleanup(@()close(f2)); %#ok<NASGU>
tl=tiledlayout(f2,2,2,"TileSpacing","compact","Padding","compact");
panels={R,D};shifts={[0 0],shift};titles=["RSWE","DAct"];
for k=1:2
    V=panels{k};s=shifts{k};ax=nexttile(tl,k);
    drawB(ax,V,s,roi,colors,xl,zl);title(ax,titles(k)+" B-mode","FontWeight","normal");
    ax=nexttile(tl,k+2);
    imagesc(ax,V.wx+s(1),V.wz+s(2),V.u);hold(ax,"on");
    colormap(ax,reqml.viz.mapColormap("wavefield",256));clim(ax,[-1 1]);
    for j=1:2,rect(ax,roi(j,:),colors(j,:),"-");end
    axisStyle(ax,xl,zl);title(ax,titles(k)+" wavefield","FontWeight","normal");
end
export(f2,t,o,fullfile(out,"bmode_wavefield_comparison"));
save(fullfile(out,"pilot_settings.mat"),"shift","common","cropNative","dactExtent","roi","nativeRoi","refFile","dactFile","o");
P.status="completed";P.output_directory=out;P.DActRoot=C.experiment_root;
P.DActProcessedRun=C.processed_run;P.ShiftMm=shift;P.CommonExtentMm=common;
P.DActExtentMm=dactExtent;P.NativeRoi=roiTable;P.Inventory=inventory;
fprintf("DAct shift [dx dz] mm: %.4f %.4f\n",shift);
fprintf("Pilot figures: %s\n",out);
end
function V=loadPanel(file,hz)
folder=fileparts(file);runFolder=fileparts(folder);
cfg=jsondecode(fileread(fullfile(runFolder,"run_config.json")));
man=jsondecode(fileread(fullfile(folder,"processing_manifest.json")));
assert(string(cfg.spatial_filter_mode)=="none"&&cfg.remove_svd_modes==0&& ...
    ~man.processing.spatial_filter.enabled&&string(man.processing.spatial_filter.type)=="none"&& ...
    man.processing.svd.removed_leading_modes==0&&man.frequency_hz==hz,"Expected unfiltered, SVD=0 input.");
[b,x,z]=basic_estimation_load_bmode(file);
S=reqml.io.load_wavefield_sample(file);assert(S.frequency_hz==hz);
u=real(double(S.wavefield_zx));a=max(abs(u),[],"all");assert(a>0);
V=struct("x",x,"z",z,"b",20*log10(max(b/max(b(:)),1e-3)), ...
    "wx",S.axes.x_m(:)'*1000,"wz",S.axes.z_m(:)*1000,"u",u/a);
for v={V.x,V.z,V.wx,V.wz}
    d=diff(v{1}(:));assert(all(d>0)&&max(abs(d-median(d)))<=1e-6*max(abs(median(d)),eps), ...
        "Nonuniform physical grid cannot be rendered with imagesc.");
end
end
function ok=inside(b,e)
tol=1e-6;ok=b(:,1)>=e(1)-tol&b(:,2)<=e(2)+tol&b(:,3)>=e(3)-tol&b(:,4)<=e(4)+tol;
end
function drawB(ax,V,s,roi,c,xl,zl)
imagesc(ax,V.x+s(1),V.z+s(2),V.b);hold(ax,"on");colormap(ax,gray(256));clim(ax,[-60 0]);
for j=1:2,rect(ax,roi(j,:),c(j,:),"-");end
axisStyle(ax,xl,zl);
end
function rect(ax,b,c,style)
rectangle(ax,"Position",[b(1),b(3),b(2)-b(1),b(4)-b(3)],"EdgeColor",c,"LineStyle",style,"LineWidth",1.2);
end
function axisStyle(ax,xl,zl)
axis(ax,"image");xlim(ax,xl);ylim(ax,zl);ax.YDir="reverse";ax.Color=[.82 .82 .82];
xlabel(ax,"x (mm)");ylabel(ax,"z (mm)");xtickformat(ax,"%.0f");ytickformat(ax,"%.0f");box(ax,"on");
end
function export(f,t,o,stem)
reqml.viz.applyFigureStyle(f,t);
reqml.viz.exportFigure(f,stem,Formats=o.Formats,ResolutionDPI=300,PdfContentType="image");
end
