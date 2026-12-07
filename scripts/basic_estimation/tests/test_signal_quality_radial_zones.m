function tests=test_signal_quality_radial_zones
tests=functiontests(localfunctions);
end
function testBoundaries(t)
[zone,d]=basic_signal_quality_radial_zones([0 2 3 5 6],zeros(1,5),[0 0],[2 5]);
verifyEqual(t,zone,["inclusion","inclusion","interface","background","background"]);
verifyEqual(t,d,[0 2 3 5 6]);
end
function testShiftAndBounds(t)
[zone,d]=basic_signal_quality_radial_zones([20 20 20 20],[26 28 30 33],[20 26],[2 5],[10 30 20 32]);
verifyEqual(t,zone,["inclusion","inclusion","interface","outside"]);
verifyEqual(t,d,[0 2 4 7]);
end
