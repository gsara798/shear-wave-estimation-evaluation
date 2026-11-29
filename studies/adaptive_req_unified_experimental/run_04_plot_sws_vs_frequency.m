function A=run_04_plot_sws_vs_frequency(o)
% Plot saved ROI means +/- spatial SD, NOT SEM/CI or mechanical error.
% Each figure compares models at the same M and physical material.
% Missing frequencies remain NaN. Optional independent mechanical bands.
arguments
 o.StatisticsFile (1,1) string
 o.ReqMLCodeRoot (1,1) string = ""
 o.OutputDirectory (1,1) string = ""
 o.ReferenceCSV (1,1) string = ""
 o.UseApproximateReference (1,1) logical = false
 o.FrequenciesHz (1,:) double = [300 400 500 600]
 o.MValues (1,:) double = [1 2 3]
 o.YLimits (1,2) double = [1 4]
 o.Formats (1,:) string = ["png","pdf"]
 o.ResolutionDPI (1,1) double {mustBePositive} = 300
 o.Visible (1,1) logical = false
end
assert(isfile(o.StatisticsFile)&&diff(o.YLimits)>0);
assert(~isempty(o.FrequenciesHz)&&all(ismember(o.FrequenciesHz,[300 400 500 600]))&&numel(unique(o.FrequenciesHz))==numel(o.FrequenciesHz));
assert(~(o.ReferenceCSV~=""&&o.UseApproximateReference),"Choose one reference policy.");
C=unified_experimental_config(ReqMLCodeRoot=o.ReqMLCodeRoot);
guard=unified_experimental_paths(C); %#ok<NASGU>
L=load(o.StatisticsFile,"T");T=L.T;
required=["case_id","phantom_type","modality","roi","material","frequency_hz","M","step_pixels","model","mean_sws_m_s","sd_sws_m_s","n_common"];
assert(all(ismember(required,string(T.Properties.VariableNames)))&&all(ismember(T.model,["v1","unified"])));
T=T(ismember(T.M,o.MValues)&ismember(T.frequency_hz,o.FrequenciesHz),:);
assert(~isempty(T),"No matching saved statistics.");
assert(height(unique(T(:,["case_id","roi","frequency_hz","M","step_pixels","model"])))==height(T));
freq=sort(o.FrequenciesHz(:));ref=table();
if o.ReferenceCSV~=""
 ref=readtable(o.ReferenceCSV,TextType="string");
 assert(all(ismember(["frequency_hz","material","lower_m_s","upper_m_s"],string(ref.Properties.VariableNames))));
 ref=ref(ismember(ref.frequency_hz,freq),:);
 assert(height(ref)==2*numel(freq)&&height(unique(ref(:,["material","frequency_hz"])))==height(ref));
 assert(all(ismember(ref.material,["soft","hard"]))&&all(isfinite(ref.lower_m_s)&isfinite(ref.upper_m_s)&ref.lower_m_s<ref.upper_m_s));
 ref.reference_status=repmat("user_supplied_mechanical_bounds",height(ref),1);
elseif o.UseApproximateReference
 ref=table([freq;freq],[repmat("soft",numel(freq),1);repmat("hard",numel(freq),1)], ...
  [repmat(1.8,numel(freq),1);repmat(2.8,numel(freq),1)], ...
  [repmat(2.0,numel(freq),1);repmat(3.2,numel(freq),1)], ...
  repmat("approximate_main_text_envelope",2*numel(freq),1), ...
  'VariableNames',["frequency_hz","material","lower_m_s","upper_m_s","reference_status"]);
end
out=o.OutputDirectory;if out=="",out=fullfile(fileparts(o.StatisticsFile),"frequency_figures");end
mkdir(out);if ~isempty(ref),writetable(ref,fullfile(out,"mechanical_reference_used.csv"));end
theme=reqml.viz.figureTheme(FontSizePt=10,ResolutionDPI=o.ResolutionDPI);
[g,G]=findgroups(T(:,["phantom_type","modality","M","step_pixels"]));
rows=cell(height(G),1);
for i=1:height(G)
 U=T(g==i,:);h=G(i,:);
 v="off";if o.Visible,v="on";end
 fig=figure("Visible",v,"Units","inches","Position",[1 1 theme.figure.double_column_width_in theme.figure.height_in]);
 if ~o.Visible,cleanup=onCleanup(@()close(fig));end %#ok<NASGU>
 t=tiledlayout(fig,1,2,"TileSpacing","compact","Padding","compact");
 for material=["soft","hard"]
  ax=nexttile(t);hold(ax,"on");col=theme.rgb.red.main;if material=="hard",col=theme.rgb.blue.main;end
  R=sortrows(ref_for(ref,material),"frequency_hz");
  if ~isempty(R)
   assert(isequal(R.frequency_hz(:),freq),"Missing material reference frequencies.");
   xx=[freq;flipud(freq)];yy=[R.lower_m_s;flipud(R.upper_m_s)];
   patch(ax,xx,yy,col,"FaceAlpha",.14,"EdgeColor","none","HandleVisibility","off");
   plot(ax,freq,R.lower_m_s,"--","Color",col,"HandleVisibility","off");
   plot(ax,freq,R.upper_m_s,"--","Color",col,"HandleVisibility","off");
  end
  for model=["v1","unified"]
   V=U(U.material==material&U.model==model,:);
   assert(numel(unique(V.frequency_hz))==height(V),"Multiple physical ROI series for same material/model/frequency.");
   y=nan(size(freq));e=y;[ok,loc]=ismember(V.frequency_hz,freq);assert(all(ok));
   y(loc)=V.mean_sws_m_s;e(loc)=V.sd_sws_m_s;
   y(loc(V.n_common==0))=NaN;e(loc(V.n_common==0))=NaN;
   style="--o";label="V1";if model=="unified",style="-s";label="Unified";end
   if any(isfinite(y))
    errorbar(ax,freq,y,e,style,"Color",col,"LineWidth",theme.style.line_width, ...
      "MarkerSize",theme.style.marker_size,"MarkerFaceColor","w","DisplayName",label);
   end
  end
  if ~isempty(findobj(ax,"Type","errorbar")),legend(ax,"Location","best","Box","off");end
  title(ax,material,"FontWeight","normal");xlabel(ax,"Frequency [Hz]");ylabel(ax,"SWS [m/s]");
  reqml.viz.applyAxisConfig(ax,struct("x_limits",[min(freq)-15 max(freq)+15],"x_ticks",freq',"y_limits",o.YLimits,"x_decimals",0,"y_decimals",1));
 end
 header=h.phantom_type+" | "+h.modality+" | M="+string(h.M);
 if o.UseApproximateReference,header=header+" | approximate reference";end
 if o.ReferenceCSV~="",header=header+" | supplied mechanical reference";end
 title(t,header,"Interpreter","none","FontWeight","normal");reqml.viz.applyFigureStyle(fig,theme);
 stem=fullfile(out,h.phantom_type+"_"+h.modality+"_M"+string(h.M)+"_step"+string(h.step_pixels));
 paths=reqml.viz.exportFigure(fig,stem,Formats=o.Formats,ResolutionDPI=o.ResolutionDPI,PdfContentType="image");
 rows{i}=table(h.phantom_type,h.modality,h.M,h.step_pixels,strjoin(paths,";"), ...
  'VariableNames',["phantom_type","modality","M","step_pixels","files"]);
 if ~o.Visible,clear cleanup;end
end
A=struct("output_directory",out,"Manifest",vertcat(rows{:}),"Reference",ref);
writetable(A.Manifest,fullfile(out,"figure_manifest.csv"));
fprintf("Saved %d frequency figures in %s\n",height(A.Manifest),out);
end
function R=ref_for(ref,material)
if isempty(ref)
 R=table(zeros(0,1),'VariableNames',["frequency_hz"]);return;
end
R=ref(ref.material==material,:);
end
