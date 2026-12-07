function basic_signal_quality_summary_plots(A,B,C,out)
%BASIC_SIGNAL_QUALITY_SUMMARY_PLOTS Descriptive quality vs frequency and retention vs SNR.
theme=reqml.viz.figureTheme(FontSizePt=10,ResolutionDPI=300);
names=string(C.roi_names(:));if isempty(names),names="full_fov";end
methods=unique(A.estimator,"stable");
combos=unique(A(:,["M","step_pixels"]),"rows","stable");
fields=["median_harmonic_snr_db","median_amplitude_rms_um","median_residual_rms_um","median_complex_repeatability_db"];
labels=["Median harmonic signal-to-residual ratio [dB]","Median patch harmonic RMS amplitude [um]", ...
    "Median residual RMS [um]","Median complex repeatability [dB]"];
for k=1:height(combos)
    M=combos.M(k);step=combos.step_pixels(k);suffix="_M"+replace(string(M),".","p")+"_step"+string(step);
    R=A(A.M==M&A.step_pixels==step,:);
    % Quality is independent of estimator on a matched grid; show one
    % all-center reference, explicitly named in the file, not duplicate curves.
    method=methods(1);if any(methods=="adaptive_req"),method="adaptive_req";end
    X=R(R.estimator==method&R.group=="all",:);
    for f=1:numel(fields)
        fig=figure("Visible","off","Color","w","Position",[100 100 680 470]);
        guard=onCleanup(@()close(fig));ax=axes(fig);hold(ax,"on");colors=lines(numel(names));
        for j=1:numel(names)
            T=sortrows(X(X.roi==names(j),:),"frequency_hz");v=T.(fields(f));v(~isfinite(v))=NaN;
            c=colors(j,:);nm=lower(names(j));
            if contains(nm,"inclusion")||contains(nm,"hard"),c=theme.rgb.blue.main;end
            if contains(nm,"background")||contains(nm,"soft"),c=theme.rgb.red.main;end
            plot(ax,T.frequency_hz,v,"-o","Color",c,"MarkerFaceColor",c,"DisplayName",replace(names(j),"_"," "));
        end
        xlabel(ax,"Frequency [Hz]");ylabel(ax,labels(f));legend(ax,"Location","best","Interpreter","none");box(ax,"on");
        reqml.viz.applyFigureStyle(fig,theme);basic_signal_quality_export(fig,fullfile(out,method+"_"+fields(f)+suffix),C.formats,"vector");
        clear guard
    end
    if isempty(B),continue;end
    for name=names(:)'
        X=R(R.estimator=="adaptive_req"&R.roi==name,:);if isempty(X),continue;end
        groups=["retained","rejected_valid"];colors=[theme.rgb.teal.main;theme.rgb.orange.main];
        if ~any(ismember(X.group,groups)),continue;end
        safe=string(matlab.lang.makeValidName(char(name)));
        for f=[1 4]
            fig=figure("Visible","off","Color","w","Position",[100 100 680 470]);
            guard=onCleanup(@()close(fig));ax=axes(fig);hold(ax,"on");
            for j=1:2
                T=sortrows(X(X.group==groups(j),:),"frequency_hz");v=T.(fields(f));v(~isfinite(v))=NaN;
                plot(ax,T.frequency_hz,v,"-o","Color",colors(j,:),"MarkerFaceColor",colors(j,:), ...
                    "DisplayName",replace(groups(j),"_"," "));
            end
            xlabel(ax,"Frequency [Hz]");ylabel(ax,labels(f));legend(ax,"Location","best");box(ax,"on");
            reqml.viz.applyFigureStyle(fig,theme);basic_signal_quality_export(fig,fullfile(out,"mask_"+safe+"_"+fields(f)+suffix),C.formats,"vector");
            clear guard
        end
        T=B(B.M==M&B.step_pixels==step&B.roi==name,:);freq=unique(T.frequency_hz);
        if isempty(T),continue;end
        edges=unique([T.snr_lower_db;T.snr_upper_db]);binLabels=strings(1,numel(edges)-1);
        for j=1:numel(binLabels)
            if isinf(edges(j)),binLabels(j)="<"+string(edges(j+1));
            elseif isinf(edges(j+1)),binLabels(j)=">="+string(edges(j));
            else,binLabels(j)=string(edges(j))+" to "+string(edges(j+1));end
        end
        fig=figure("Visible","off","Color","w","Position",[100 100 760 470]);guard=onCleanup(@()close(fig));
        ax=axes(fig);hold(ax,"on");colors=lines(numel(freq));
        for j=1:numel(freq)
            W=sortrows(T(T.frequency_hz==freq(j),:),"snr_lower_db");
            plot(ax,1:height(W),W.retention_of_original_valid_pct,"-o","Color",colors(j,:),"DisplayName",string(freq(j))+" Hz");
        end
        xticks(ax,1:numel(binLabels));xticklabels(ax,binLabels);xtickangle(ax,25);ylim(ax,[0 100]);
        xlabel(ax,"Harmonic signal-to-residual ratio [dB]");ylabel(ax,"Retention of original valid centers [%]");
        legend(ax,"Location","best");box(ax,"on");reqml.viz.applyFigureStyle(fig,theme);
        basic_signal_quality_export(fig,fullfile(out,"retention_by_snr_"+safe+suffix),C.formats,"vector");clear guard
    end
end
end
