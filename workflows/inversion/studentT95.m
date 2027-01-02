function critical = studentT95(df)
% Two-sided Student t critical value, using base MATLAB's inverse beta CDF.
b=betaincinv(0.05,df/2,0.5);
critical=sqrt(df*(1-b)/b);
end
