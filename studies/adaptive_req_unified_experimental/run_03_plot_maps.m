function A=run_03_plot_maps(o)
% Saved-only matched SWS and q maps, plus verified B-mode overlays.
arguments
 o.DataRoot (1,1) string = ""
 o.ReqMLCodeRoot (1,1) string = ""
 o.ModelFile (1,1) string = ""
 o.SelectedCaseIDs (1,:) string = strings(1,0)
 o.FrequenciesHz (1,:) double = [300 400 500 600]
 o.MValues (1,:) double = 2
 o.StepPixels (1,1) double {mustBePositive,mustBeInteger} = 3
 o.Mode (1,1) string = "plan"
 o.SwsLimits (1,2) double = [1.5 3.5]
 o.QLimits (1,2) double = [0 1]
 o.SwsDeltaLimit (1,1) double {mustBePositive} = .6
 o.QDeltaLimit (1,1) double {mustBePositive} = .25
 o.OverlayAlpha (1,1) double = .7
 o.ShowBmode (1,1) logical = true
 o.Formats (1,:) string = ["png","pdf"]
 o.ResolutionDPI (1,1) double {mustBePositive} = 300
 o.Visible (1,1) logical = false
end
assert(ismember(o.Mode,["plan","run"])&&diff(o.SwsLimits)>0&&diff(o.QLimits)>0&&o.OverlayAlpha>=0&&o.OverlayAlpha<=1);
C=unified_experimental_config(DataRoot=o.DataRoot,ReqMLCodeRoot=o.ReqMLCodeRoot,ModelFile=o.ModelFile, ...
 SelectedCaseIDs=o.SelectedCaseIDs,FrequenciesHz=o.FrequenciesHz,MValues=o.MValues,StepPixels=o.StepPixels);
J=C.Jobs;J.ready=J.sample_ready&J.v1_ready&J.unified_ready;A=C;A.Jobs=J;
disp(J(:,["case_id","frequency_hz","M","ready"]));
if o.Mode=="plan",return;end
assert(any(J.ready),"No matched saved maps.");
guard=unified_experimental_paths(C); %#ok<NASGU>
theme=reqml.viz.figureTheme(FontSizePt=10,ResolutionDPI=o.ResolutionDPI);
out=fullfile(C.output_directory,"map_reports",string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));
mkdir(out);logs=cell(0,1);audit=cell(0,1);
J.status=repmat("missing_input",height(J),1);J.message=strings(height(J),1);J.bmode_status=strings(height(J),1);
for i=find(J.ready)'
 j=J(i,:);
 try
  D=load_unified_experimental_pair(j);
  S1=D.cs(:,:,1);S2=D.cs(:,:,2);Q1=D.q(:,:,1);Q2=D.q(:,:,2);
  S1(~D.common)=NaN;S2(~D.common)=NaN;Q1(~D.commonQ)=NaN;Q2(~D.commonQ)=NaN;
  base=fullfile(out,j.case_id,string(j.frequency_hz)+"Hz","M"+string(j.M),"step"+string(j.step_pixels));
  header=replace(j.case_id,"_"," ")+" | "+string(j.frequency_hz)+" Hz | M="+string(j.M);
  B=struct("available",false,"reason","disabled");
  if o.ShowBmode,B=load_adaptive_req_final_bmode(j.manifest_file,D.v1);end
  J.bmode_status(i)=string(B.reason);if B.available,J.bmode_status(i)="available";end
  families=["sws","quantile"];if B.available,families(end+1)="sws_bmode";end
  for f=families
   if f=="quantile"
    maps={Q1,Q2,Q2-Q1};limits=[o.QLimits;o.QLimits;-o.QDeltaLimit o.QDeltaLimit];kind=["q","q","phase"];unit=["q","q","Delta q"];
   else
    maps={S1,S2,S2-S1};limits=[o.SwsLimits;o.SwsLimits;-o.SwsDeltaLimit o.SwsDeltaLimit];kind=["sws","sws","phase"];unit=repmat("SWS [m/s]",1,3);
   end
   [paths,T]=render(D,B,f,maps,limits,kind,unit,header,fullfile(base,f),theme,o);
   logs{end+1,1}=table(j.case_id,j.frequency_hz,j.M,j.step_pixels,f,strjoin(paths,";"),'VariableNames',["case_id","frequency_hz","M","step_pixels","family","files"]);
   T.case_id=repmat(j.case_id,height(T),1);T.frequency_hz=repmat(j.frequency_hz,height(T),1);T.M=repmat(j.M,height(T),1);T.family=repmat(f,height(T),1);
   audit{end+1,1}=T;
  end
  J.status(i)="completed";
 catch e
  J.status(i)="failed";J.message(i)=string(getReport(e,"extended","hyperlinks","off"));
  fprintf("FAILED %s: %s\n",j.case_id,e.message);
 end
end
writetable(J,fullfile(out,"input_manifest.csv"));
if ~isempty(logs),writetable(vertcat(logs{:}),fullfile(out,"figure_manifest.csv"));writetable(vertcat(audit{:}),fullfile(out,"color_limit_audit.csv"));end
A.Jobs=J;A.output_directory=out;disp(groupsummary(J,"status"));
end
function [paths,T]=render(D,B,f,maps,limits,kind,unit,header,base,theme,o)
v="off";if o.Visible,v="on";end
fig=figure("Visible",v,"Units","inches","Position",[1 1 1.5*theme.figure.double_column_width_in theme.figure.height_in]);
if ~o.Visible,cleanup=onCleanup(@()close(fig));end %#ok<NASGU>
t=tiledlayout(fig,1,3,"TileSpacing","compact","Padding","compact");
titles=["V1","Unified","Unified - V1"];parts=cell(3,1);
for k=1:3
 ax=nexttile(t);hold(ax,"on");a=double(isfinite(maps{k}));
 if f=="sws_bmode"&&k<3
  gray=max(0,min(1,(double(B.image_db)+60)/60));
  image(ax,double(B.x_mm),double(B.z_mm),repmat(gray,1,1,3));a=a*o.OverlayAlpha;
 end
 imagesc(ax,D.x,D.z,maps{k},"AlphaData",a);
 axis(ax,"image");ax.YDir="normal";ax.Color=theme.fills.gray.light;
 colormap(ax,reqml.viz.mapColormap(kind(k),257));
 reqml.viz.applyAxisConfig(ax,struct("x_limits",[min(D.x) max(D.x)],"y_limits",[min(D.z) max(D.z)],"x_decimals",1,"y_decimals",1));
 for ri=1:numel(D.spec.rois)
  R=D.spec.rois(ri);
  c=double(R.center_mm(:)');sz=double(R.size_mm(:)');
  rectangle(ax,"Position",[c-sz/2 sz],"EdgeColor",theme.rgb.gray.dark,"LineWidth",theme.style.line_width);
 end
 xlabel(ax,"x [mm]");if k==1,ylabel(ax,"z [mm]");end
 title(ax,titles(k),"FontWeight","normal");
 cb=colorbar(ax);cb.Label.String=unit(k);reqml.viz.applyColorbarConfig(ax,cb,struct("limits",limits(k,:),"tick_count",3));
 Z=maps{k};Z=Z(isfinite(Z));n=numel(Z);lo=nnz(Z<limits(k,1));hi=nnz(Z>limits(k,2));
 parts{k}=table(titles(k),limits(k,1),limits(k,2),n,lo,hi,(lo+hi)/max(n,1),'VariableNames',["panel","clim_min","clim_max","n_finite","n_below","n_above","fraction_clipped"]);
end
title(t,header,"Interpreter","none","FontWeight","normal");reqml.viz.applyFigureStyle(fig,theme);
paths=reqml.viz.exportFigure(fig,base,Formats=o.Formats,ResolutionDPI=o.ResolutionDPI,PdfContentType="image");T=vertcat(parts{:});
end
