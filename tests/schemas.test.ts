import { describe, expect, it } from "vitest";
import { changeOrderSchema, clientSchema, projectSchema, scopeSchema } from "@/lib/schemas";

describe("input schemas",()=>{
  it("accepts a valid client and rejects an invalid email",()=>{
    expect(clientSchema.safeParse({name:"Ada Lovelace",email:"ada@example.test",company:"Analytical Engines",phone:""}).success).toBe(true);
    expect(clientSchema.safeParse({name:"Ada",email:"not-an-email"}).success).toBe(false);
  });
  it("requires a nonnegative budget and a valid client id",()=>{
    expect(projectSchema.safeParse({name:"Website",clientId:"00000000-0000-4000-8000-000000000001",budget:1000,pricingType:"fixed"}).success).toBe(true);
    expect(projectSchema.safeParse({name:"Website",clientId:"bad",budget:-1,pricingType:"fixed"}).success).toBe(false);
  });
  it("caps user provided scope lists",()=>{
    expect(scopeSchema.safeParse({title:"Website",summary:"",deliverables:["Homepage"],exclusions:[],milestones:[],includedRevisions:2,paymentTerms:"Net 15"}).success).toBe(true);
    expect(scopeSchema.safeParse({title:"",summary:"",deliverables:[],exclusions:[],milestones:[],includedRevisions:-1,paymentTerms:""}).success).toBe(false);
  });
  it("rejects negative additions and unbounded timeline changes",()=>{
    expect(changeOrderSchema.safeParse({changeRequestId:"00000000-0000-4000-8000-000000000001",price:0,estimatedHours:2,deadlineImpactDays:3,details:"Extra integration"}).success).toBe(true);
    expect(changeOrderSchema.safeParse({changeRequestId:"00000000-0000-4000-8000-000000000001",price:-20,estimatedHours:2,deadlineImpactDays:-1,details:"Bad"}).success).toBe(false);
  });
});
