export const PLAN_LIMITS={starter:{activeProjects:3,teamMembers:1},pro:{activeProjects:50,teamMembers:5},agency:{activeProjects:500,teamMembers:20},lifetime:{activeProjects:500,teamMembers:20}} as const;
export type PaidPlan=keyof typeof PLAN_LIMITS;
