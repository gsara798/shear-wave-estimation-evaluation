function P=run_inclusion_dact_cropped(pilot,o)
%RUN_INCLUSION_DACT_CROPPED Create and evaluate an independent cropped DAct acquisition.
% Use the accepted run_inclusion_dact_pilot result. Cropping precedes SWS
% estimation. No interpolation, filtering, normalization, or raw data copy.
% Original acquisition metadata remain native; provenance records the translation.
% Stages can be run separately; preparation never rewrites a matching checkpoint.
arguments
    pilot (1,1) struct
    o.Mode (1,1) string {mustBeMember(o.Mode,["plan","prepare","estimate","quality","analysis","all"])} = "plan"
    o.DestinationRoot (1,1) string = fullfile(getenv("HOME"),"local","adaptive-req-paper","data","experimental","acquisitions","2026-12-05","2026Dec05_Inc_DAct_cropped")
    o.EwpRoot (1,1) string = fullfile(getenv("HOME"),"local","experimental-wavefield-processing")
    o.UseParallel (1,1) logical = true
    o.PlotMaps (1,1) logical = true
    o.Formats (1,:) string = ["png","pdf"]
end
assert(string(pilot.status)=="completed","Run and approve the DAct alignment pilot first.");
source=string(pilot.DActRoot);sourceRun=string(pilot.DActProcessedRun);
dest=o.DestinationRoot;shift=double(pilot.ShiftMm);extent=double(pilot.CommonExtentMm);
assert(ismember(sourceRun,["not_filtered","not_filtered_concat"]));
assert(isfolder(source)&&source~=dest&&~startsWith(dest,source+filesep)&&~startsWith(source,dest+filesep));
assert(numel(shift)==2&&all(isfinite(shift))&&numel(extent)==4&&all(isfinite(extent))&&extent(2)>extent(1)&&extent(4)>extent(3));
assert(~isempty(o.Formats)&&all(ismember(o.Formats,["png","pdf"])));
freq=(300:100:600)';
parentRoot=fullfile(source,"processed",sourceRun);
targetRoot=fullfile(dest,"processed","not_filtered");
C=basic_estimation_settings("all");
C.experiment_root=dest;C.processed_run="not_filtered";C.estimation_run="not_filtered";
C.frequencies=freq';C.M_values=2;C.step_pixels=2;
C.estimators=["req_directional","req_diffuse","aia","adaptive_req"];
C.apply_quality_mask=true;C.use_parallel=o.UseParallel;C.resume=true;
C.roi_names=["background";"inclusion"];C.roi_bounds_mm=[26 31 10 15;16 21 21 26];
C.formats=o.Formats;C.show_bmode=true;
C.signal_quality.interface_type="none";C.signal_quality.interface_parameters_mm=[];
oldPath=path;guard=onCleanup(@()path(oldPath)); %#ok<NASGU>
addpath(fullfile(C.code_root,"src"),"-begin");
configFile=fullfile(parentRoot,"run_config.json");
cfg=jsondecode(fileread(configFile));
assert(string(cfg.spatial_filter_mode)=="none"&&cfg.remove_svd_modes==0,"Parent must be unfiltered, SVD=0.");
assert(~isfield(cfg,"spatial_crop"),"Do not derive a crop from another crop.");
% Preflight all four inputs before publishing any derived data.
parts=cell(numel(freq),1);manifests=parts;rows=table();
for k=1:numel(freq)
    hz=freq(k);name=sprintf("%gHz",hz);
    input=fullfile(parentRoot,name);output=fullfile(targetRoot,name);
    sampleFile=fullfile(input,"wavefield_sample.mat");mf=fullfile(input,"processing_manifest.json");
    man=jsondecode(fileread(mf));S=reqml.io.load_wavefield_sample(sampleFile);
    w=S.raw_sample;
    assert(S.frequency_hz==hz&&man.frequency_hz==hz&&S.analysis_ready&&~S.has_truth);
    assert(~isfield(w.provenance,"spatial_crop"),"Nested crop is not supported.");
    assert(string(man.source_file)==string(w.provenance.source_file)&& ...
        ~man.processing.spatial_filter.enabled&&string(man.processing.spatial_filter.type)=="none"&& ...
        man.processing.svd.removed_leading_modes==0,"Parent sample/manifest mismatch.");
    x=double(w.coordinates.x_m(:)')+shift(1)*1e-3;
    z=double(w.coordinates.z_m(:))+shift(2)*1e-3;
    tol=1e-10;e=extent*1e-3;
    ix=find(x>=e(1)-tol&x<=e(2)+tol);iz=find(z>=e(3)-tol&z<=e(4)+tol);
    assert(numel(ix)>1&&numel(iz)>1,"Empty crop at %g Hz.",hz);
    [~,bx,bz]=basic_estimation_load_bmode(sampleFile);
    bx=bx+shift(1);bz=bz+shift(2);
    % Check the common ROIs against both the cropped field and native anatomy.
    b=C.roi_bounds_mm;fieldExtent=1000*[x(ix(1)) x(ix(end)) z(iz(1)) z(iz(end))];
    assert(all(inside(b,fieldExtent))&&all(inside(b,[bx(1) bx(end) bz(1) bz(end)])), ...
        "A frozen ROI falls outside DAct coverage at %g Hz.",hz);
    crop=struct("version","dact_spatial_crop_v1","parent_sample",basic_estimation_file_id(sampleFile), ...
        "parent_manifest",basic_estimation_file_id(mf),"parent_config",basic_estimation_file_id(configFile), ...
        "shift_mm",shift,"display_extent_mm",extent,"field_extent_mm",fieldExtent, ...
        "x_indices",[ix(1) ix(end)],"z_indices",[iz(1) iz(end)]);
    w.coordinates.x_m=x(ix);w.coordinates.z_m=z(iz);
    w.wavefield.data_zx=w.wavefield.data_zx(iz,ix);
    w.provenance.spatial_crop=crop; % raw source_file and acquisition origins unchanged
    man.output_file=fullfile(output,"wavefield_sample.mat");
    man.spatial_crop=crop;
    parts{k}=w;manifests{k}=man;
    rows=[rows;table(hz,sampleFile,string(man.output_file),numel(ix),numel(iz), ...
        fieldExtent(1),fieldExtent(2),fieldExtent(3),fieldExtent(4), ...
        'VariableNames',["frequency_hz","parent_sample","cropped_sample","nx","nz","xmin_mm","xmax_mm","zmin_mm","zmax_mm"])]; %#ok<AGROW>
end
disp(rows);
P=struct("status","planned","DestinationRoot",dest,"Config",C,"Inventory",rows, ...
    "ShiftMm",shift,"CommonExtentMm",extent,"Reports",table());
if o.Mode=="plan",return;end
% Freeze the derived run contract. A different crop must use a new destination.
cfg.spatial_crop=struct("version","dact_spatial_crop_v1","parent_root",source, ...
    "parent_processed_run",sourceRun,"parent_config",basic_estimation_file_id(configFile), ...
    "shift_mm",shift,"display_extent_mm",extent);
dstConfig=fullfile(targetRoot,"run_config.json");
if isfile(dstConfig)
    assert(sameJSON(dstConfig,cfg),"Destination uses another crop/configuration. Select a new DestinationRoot.");
else
    assert(ismember(o.Mode,["prepare","all"]),"Run prepare first.");
    assert(~isfolder(targetRoot)||isempty(dir(fullfile(targetRoot,"*Hz"))),"Existing outputs without a crop contract.");
    mkdir(targetRoot);writeJSON(dstConfig,cfg);
end
for k=1:numel(freq)
    hz=freq(k);file=rows.cropped_sample(k);folder=string(fileparts(file));
    mf=fullfile(folder,"processing_manifest.json");w=parts{k};man=manifests{k};
    if isfolder(folder)
        assert(isfile(file)&&isfile(mf),"Incomplete derived frequency directory: %s",folder);
        L=load(file,"wavefield_sample");
        assert(isequaln(L.wavefield_sample,w)&&sameJSON(mf,man), ...
            "Existing crop differs from source: %s. Select a new destination.",folder);
    else
        assert(ismember(o.Mode,["prepare","all"]),"Run prepare first: %g Hz missing.",hz);
        tmp=string(tempname(char(targetRoot)));mkdir(tmp);
        cleaner=onCleanup(@()removeTemp(tmp));
        wavefield_sample=w; %#ok<NASGU>
        save(fullfile(tmp,"wavefield_sample.mat"),"wavefield_sample","-v7.3");
        writeJSON(fullfile(tmp,"processing_manifest.json"),man);
        reqml.io.load_wavefield_sample(fullfile(tmp,"wavefield_sample.mat"));
        assert(~isfolder(folder));[ok,msg]=movefile(tmp,folder);assert(ok,"%s",msg);
        clear cleaner
    end
    % Reuse the standard loaders to validate the derived physical coordinates.
    reqml.io.load_wavefield_sample(file);basic_estimation_load_bmode(file);
end
P.status="prepared";
if o.Mode=="prepare",return;end
if ismember(o.Mode,["estimate","all"])
    P.Estimates=basic_estimation_multi(C,"estimate");
    P.Mask=basic_estimation_multi(C,"mask");
    P.status="estimated";
end
if ismember(o.Mode,["quality","all"])
    assert(isfolder(fullfile(o.EwpRoot,"src")),"EWP source missing.");
    addpath(fullfile(o.EwpRoot,"src"),"-begin");
    for k=1:numel(freq)
        % Compute/reuse temporal quality on the ORIGINAL acquisition only.
        % EWP reconstructs the original saved Loupas/plateau settings.
        parent=rows.parent_sample(k);
        [Q,~]=ewp.computeSignalQuality(parent,UseParallel=o.UseParallel,Resume=true);
        parentQuality=fullfile(fileparts(parent),"signal_quality.mat");
        file=rows.cropped_sample(k);folder=string(fileparts(file));
        mf=fullfile(folder,"processing_manifest.json");out=fullfile(folder,"signal_quality.mat");
        identity=struct("version","unfiltered_harmonic_ols_v1", ...
            "sample",basic_estimation_file_id(file),"manifest",basic_estimation_file_id(mf), ...
            "raw",basic_estimation_file_id(Q.source_raw));
        qCrop=struct("version","dact_quality_crop_v1","parent_quality",basic_estimation_file_id(parentQuality), ...
            "shift_mm",shift,"display_extent_mm",extent);
        if isfile(out)
            L=load(out,"signal_quality","identity");
            assert(isequaln(L.identity,identity)&&isfield(L.signal_quality,"spatial_crop")&& ...
                isequaln(L.signal_quality.spatial_crop,qCrop), ...
                "Existing quality sidecar does not match the derived crop.");
            continue
        end
        % Retain native quality samples bracketing the crop boundaries so
        % patch pooling can use physical support without extrapolation.
        x=double(Q.x_m(:)')+shift(1)*1e-3;z=double(Q.z_m(:))+shift(2)*1e-3;
        ix=bracket(x,extent(1:2)*1e-3);iz=bracket(z,extent(3:4)*1e-3);
        shape=[numel(z) numel(x)];
        fields=["signal_power_m2","residual_power_m2","harmonic_snr_db","r_squared", ...
            "amplitude_m","residual_rms_m","complex_mean_power_m2","complex_variability_m2", ...
            "complex_repeatability_db","fit_valid","repeatability_valid"];
        for name=fields
            assert(isequal(size(Q.(name)),shape),"Unexpected native quality shape.");
            V=Q.(name);Q.(name)=V(iz,ix);
        end
        Q.x_m=x(ix);Q.z_m=z(iz);Q.source_sample=file;Q.spatial_crop=qCrop;
        signal_quality=Q; %#ok<NASGU>
        tmp=string(tempname(char(folder)))+".mat";
        cleaner=onCleanup(@()deleteTemp(tmp));
        save(tmp,"signal_quality","identity","-v7.3");
        assert(~isfile(out));[ok,msg]=movefile(tmp,out);assert(ok,"%s",msg);
        clear cleaner
    end
    P.status="quality_ready";
end
if ismember(o.Mode,["analysis","all"])
    J=basic_estimation_jobs(C);
    assert(all(isfile(J.estimate_file))&&all(isfile(J.mask_file(J.estimator=="adaptive_req"))), ...
        "Run estimate (including QM) first.");
    assert(all(isfile(replace(J.sample_file,"wavefield_sample.mat","signal_quality.mat"))), ...
        "Run quality first.");
    basic_estimation_multi(C,"roi");
    Pfig=basic_estimation_multi(C,"roi_plot");
    if o.PlotMaps,basic_estimation_multi(C,"visualize");end
    Cq=C;Cq.estimators="adaptive_req";Q=basic_signal_quality_analysis(Cq);
    P.Reports=table("inc_dact",dest,string(Pfig.source_csv),string(Pfig.output_directory),string(Q.output_directory), ...
        'VariableNames',["case_id","experiment_root","roi_csv","roi_figure_directory","quality_directory"]);
    P.status="completed";disp(P.Reports);
end
end
function ok=inside(b,e)
tol=1e-6;ok=b(:,1)>=e(1)-tol&b(:,2)<=e(2)+tol&b(:,3)>=e(3)-tol&b(:,4)<=e(4)+tol;
end
function ix=bracket(x,e)
a=find(x<=e(1),1,"last");b=find(x>=e(2),1,"first");
if isempty(a),a=1;end
if isempty(b),b=numel(x);end
assert(b>a);ix=a:b;
end
function ok=sameJSON(file,value)
ok=isequaln(jsondecode(fileread(file)),jsondecode(jsonencode(value)));
end
function writeJSON(file,value)
fid=fopen(file,"w");assert(fid>=0,"Cannot write %s",file);
g=onCleanup(@()fclose(fid)); %#ok<NASGU>
fprintf(fid,"%s\n",jsonencode(value,PrettyPrint=true));
end
function removeTemp(p)
if isfolder(p),rmdir(p,"s");end
end
function deleteTemp(p)
if isfile(p),delete(p);end
end
