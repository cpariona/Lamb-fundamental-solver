function [selected,review] = ocePlateResolutionPolicy(mode,f,cp,groupId,source,direct,guards,diagnostic)
% Apply the conservative first-null policy to original direction-matched rows.
% The guard defines a study policy, not a physical impossibility.
kappa=nan(size(cp));
kappa(direct)=f(direct)./cp(direct);
guard=guards(source);
groups=unique(groupId(direct));
consensus=false(size(cp));
replicated=false(size(cp));
lower=Inf;
for j=1:numel(groups)
    rows=direct & groupId==groups(j);
    consensus(rows)=abs(kappa(rows)-median(kappa(rows)))>guard(rows);
    if median(kappa(rows)-guard(rows))>0
        lower=min(lower,groups(j));
    end
    replicated(rows)=numel(unique(source(rows)))>=2;
end
reason=strings(size(cp));
reason(~direct)="unsupported";
reason(direct & kappa<=guard)="below_guard";
reason(direct & reason=="" & groupId<lower)="below_domain";
if mode=="Pulse"
    reason(direct & reason=="" & ~replicated)="single_acquisition";
end
selected=reason=="";

% These triggers describe repeat disagreement and make no claim about mode identity.
[groups,~,id]=unique(groupId(selected));
logCp=nan(size(cp));
logCp(selected)=log(cp(selected));
trigger=false(size(cp));
if mode=="Pulse" && ~isempty(groups)
    counts=accumarray(id,1,[numel(groups),1]);
    deviation=nan(size(cp));
    centers=accumarray(id,logCp(selected),[numel(groups),1],@median);
    deviation(selected)=abs(logCp(selected)-centers(id));
end
for j=1:numel(groups)
    rows=selected & groupId==groups(j);
    if mode=="QH"
        near=groups(max(1,j-1):min(end,j+1));
        pool=logCp(selected & ismember(groupId,near));
        center=median(pool);
        scale=1.4826*median(abs(pool-center));
        if scale>0,trigger(rows)=abs(logCp(rows)-center)>3*scale;end
    else
        % Assessment cross-acquisition scale: local +/-25 bins, median of
        % nonzero deviations, using its size-specific consistency factors.
        near=max(1,j-25):min(numel(groups),j+25);
        for n=[3 2]
            pool=deviation(selected & ismember(groupId,groups(near(counts(near)==n))));
            pool=pool(pool>0);
            if isempty(pool),continue;end
            factor=1.4504;
            if n==2,factor=2.0973;end
            trigger(rows)=deviation(rows)>3.5*factor*median(pool);
            break
        end
    end
end
review=table(reason,consensus,diagnostic & direct,trigger,'VariableNames', ...
    {'policyExclusionReason','alertConsensusDeviation','alertDiagnosticNotEvaluable','alertRobustTrigger'});
end
