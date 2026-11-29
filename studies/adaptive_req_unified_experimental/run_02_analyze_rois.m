function A=run_02_analyze_rois(o)
% Matched descriptive ROI analysis. No experimental truth or MAPE assumed.
arguments
 o.DataRoot (1,1) string = ""
 o.ReqMLCodeRoot (1,1) string = ""
 o.ModelFile (1,1) string = ""
 o.SelectedCaseIDs (1,:) string = strings(1,0)
 o.FrequenciesHz (1,:) double = [300 400 500 600]
 o.MValues (1,:) double = 2
 o.StepPixels (1,1) double {mustBePositive,mustBeInteger} = 3
 o.Mode (1,1) string = "plan"
end
assert(ismember(o.Mode,["plan","run"]));
C=unified_experimental_config(DataRoot=o.DataRoot,ReqMLCodeRoot=o.ReqMLCodeRoot,ModelFile=o.ModelFile, ...
 SelectedCaseIDs=o.SelectedCaseIDs,FrequenciesHz=o.FrequenciesHz,MValues=o.MValues,StepPixels=o.StepPixels);
J=C.Jobs;J.ready=J.sample_ready&J.v1_ready&J.unified_ready;A=C;A.Jobs=J;
disp(J(:,["case_id","frequency_hz","M","ready"]));
if o.Mode=="plan",return;end
assert(any(J.ready),"No matched saved estimates.");
guard=unified_experimental_paths(C); %#ok<NASGU>
rows=cell(0,1);pairs=rows;J.status=repmat("missing_input",height(J),1);J.message=strings(height(J),1);
for i=find(J.ready)'
 j=J(i,:);
 try
  D=load_unified_experimental_pair(j);rr=D.spec.rois;
  tmp=cell(2*numel(rr),1);ptmp=cell(numel(rr),1);
  modality="sp";if endsWith(j.case_id,"_rswe"),modality="rswe";end
  for a=1:numel(rr)
   R=rr(a);c=double(R.center_mm(:)');sz=double(R.size_mm(:)');
   in=(D.x>=c(1)-sz(1)/2&D.x<=c(1)+sz(1)/2)& ...
       (D.z>=c(2)-sz(2)/2&D.z<=c(2)+sz(2)/2);
   n=nnz(in);v=in&D.common;vq=in&D.commonQ;
   assert(n>0,"Empty physical ROI.");
   material="soft";
   if string(R.name)=="hard"||string(R.name)=="inclusion_core"||contains(j.case_id,"10perc"),material="hard";end
   for k=1:2
    model="v1";if k==2,model="unified";end
    Z=D.cs(:,:,k);Q=D.q(:,:,k);s=Z(v);q=Q(vq);nOwn=nnz(in&D.valid(:,:,k));
    tmp{(a-1)*2+k}=table(j.case_id,D.spec.phantom_type,modality,string(R.name),material,j.frequency_hz,j.M,j.step_pixels,model, ...
      n,nOwn,nnz(v),100*nOwn/n,100*nnz(v)/n, ...
      avg(s),med(s),sd(s),100*sd(s)/avg(s),pct(s,75)-pct(s,25),pct(s,5),pct(s,95), ...
      nnz(vq),med(q),sd(q), ...
      'VariableNames',["case_id","phantom_type","modality","roi","material","frequency_hz","M","step_pixels","model", ...
      "roi_pixels","n_valid","n_common","coverage_pct","common_coverage_pct","mean_sws_m_s","median_sws_m_s", ...
      "sd_sws_m_s","cv_pct","iqr_sws_m_s","p05_sws_m_s","p95_sws_m_s","n_common_q","median_q","sd_q"]);
   end
   S1=D.cs(:,:,1);S2=D.cs(:,:,2);Q1=D.q(:,:,1);Q2=D.q(:,:,2);d=S2(v)-S1(v);dq=Q2(vq)-Q1(vq);
   ptmp{a}=table(j.case_id,D.spec.phantom_type,modality,string(R.name),material,j.frequency_hz,j.M,j.step_pixels, ...
     n,nnz(v),avg(d),med(d),avg(abs(d)),sd(d),avg(dq),med(dq), ...
     'VariableNames',["case_id","phantom_type","modality","roi","material","frequency_hz","M","step_pixels", ...
     "roi_pixels","n_common","mean_delta_sws_m_s","median_delta_sws_m_s","mean_abs_delta_sws_m_s","sd_delta_sws_m_s","mean_delta_q","median_delta_q"]);
  end
  rows{end+1,1}=vertcat(tmp{:});pairs{end+1,1}=vertcat(ptmp{:});
  J.status(i)="completed";
 catch e
  J.status(i)="failed";J.message(i)=string(getReport(e,"extended","hyperlinks","off"));
  fprintf("FAILED %s %gHz M%g: %s\n",j.case_id,j.frequency_hz,j.M,e.message);
 end
end
out=fullfile(C.output_directory,"roi_reports",string(datetime("now","Format","yyyyMMdd_HHmmss_SSS")));
mkdir(out);writetable(J,fullfile(out,"input_manifest.csv"));
assert(~isempty(rows),"All paired analyses failed. See %s",out);
T=vertcat(rows{:});P=vertcat(pairs{:});
writetable(T,fullfile(out,"roi_statistics.csv"));writetable(P,fullfile(out,"paired_roi_changes.csv"));
% Frequency slopes use equally weighted observed frequencies; not a
% viscoelastic fit. No interpolation or inference of missing points.
[g,F]=findgroups(T(:,["case_id","roi","model","M","step_pixels"]));
F.n_frequencies=splitapply(@(x,y)nnz(isfinite(x)&isfinite(y)),T.frequency_hz,T.mean_sws_m_s,g);
F.slope_m_s_per_100Hz=splitapply(@slope,T.frequency_hz,T.mean_sws_m_s,g);
writetable(F,fullfile(out,"frequency_slopes.csv"));
save(fullfile(out,"roi_analysis.mat"),"T","P","F","J","-v7.3");
A.Jobs=J;A.Statistics=T;A.Paired=P;A.FrequencySlopes=F;A.report_directory=out;
A.statistics_file=fullfile(out,"roi_analysis.mat");disp(groupsummary(J,"status"));
end
function y=avg(x)
y=NaN;if ~isempty(x),y=mean(x);end
end
function y=med(x)
y=NaN;if ~isempty(x),y=median(x);end
end
function y=sd(x)
y=NaN;if numel(x)>1,y=std(x,0);end
end
function y=pct(x,p)
y=NaN;if ~isempty(x),y=prctile(x,p);end
end
function y=slope(x,v)
ok=isfinite(x)&isfinite(v);y=NaN;if nnz(ok)>=2,b=polyfit(x(ok)/100,v(ok),1);y=b(1);end
end
