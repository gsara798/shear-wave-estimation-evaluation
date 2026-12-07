function tests=test_signal_quality_interface
tests=functiontests(localfunctions);
end
function testCircle(t)
[d,c]=basic_signal_quality_interface([0 3 4 5 6],[0 0 0 0 0],1,"circle",[0 0 4]);
verifyEqual(t,d,[-4 -1 0 1 2]);verifyEqual(t,c,[0 0 1 0 0]);
[d,c]=basic_signal_quality_interface([3.5 4.5],[0 0],1,"circle",[0 0 4]);
verifyEqual(t,d,[-.5 .5]);verifyEqual(t,c,[1 1]);
end
function testLine(t)
[d,c]=basic_signal_quality_interface([0 2 4],[1 2 4],1.5,"line",[0 2 5 2]);
verifyEqual(t,d,[-1 0 2]);verifyEqual(t,c,[1 1 0]);
end
function testNone(t)
[d,c]=basic_signal_quality_interface([1 2],[3 4],1,"none",[]);
verifyTrue(t,all(isnan(d)));verifyTrue(t,all(isnan(c)));
end
