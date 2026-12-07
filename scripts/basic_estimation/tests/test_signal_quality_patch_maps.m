function tests=test_signal_quality_patch_maps
tests=functiontests(localfunctions);
end
function testPowerPooling(t)
Q=fixture();P=basic_signal_quality_patch_maps(Q,1,1,1,1);
verifyEqual(t,P.n_native,9);verifyEqual(t,P.n_fit_valid,8);
verifyEqual(t,P.signal_power_m2,mean(2:9),"AbsTol",1e-12);
verifyEqual(t,P.residual_power_m2,1,"AbsTol",1e-12);
verifyEqual(t,P.harmonic_snr_db,10*log10(mean(2:9)),"AbsTol",1e-12);
verifyEqual(t,P.complex_repeatability_db,10*log10(4),"AbsTol",1e-12);
end
function testUndefined(t)
Q=fixture();Q.fit_valid(:)=false;Q.repeatability_valid(:)=false;
P=basic_signal_quality_patch_maps(Q,1,1,1,1);
verifyEqual(t,P.n_fit_valid,0);verifyTrue(t,isnan(P.harmonic_snr_db));verifyTrue(t,isnan(P.complex_repeatability_db));
end
function Q=fixture()
Q=struct("x_m",0:2,"z_m",(0:2)',"signal_power_m2",reshape(1:9,3,3), ...
    "residual_power_m2",ones(3),"amplitude_m",ones(3),"complex_mean_power_m2",4*ones(3), ...
    "complex_variability_m2",ones(3),"fit_valid",true(3),"repeatability_valid",true(3));
Q.fit_valid(1)=false;Q.signal_power_m2(1)=NaN;
end
