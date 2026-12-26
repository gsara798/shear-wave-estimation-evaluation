function [names,fields,labels]=paper_experimental_angular_descriptors()
%PAPER_EXPERIMENTAL_ANGULAR_DESCRIPTORS Paper notation and saved feature names.
orders=[1 2 4];
names=["H_theta","A"+string(orders)];
fields=["ang_entropy","ang_moment_"+string(orders)];
labels=["H_{\theta}","A_{"+string(orders)+"}"];
end
