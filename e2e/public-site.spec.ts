import { expect, test } from "@playwright/test";

test("landing page exposes a clear sign-up path",async({page})=>{
  await page.goto("/");
  await expect(page.getByRole("heading",{name:/good work deserves a clear scope/i})).toBeVisible();
  await expect(page.getByRole("link",{name:/start your workspace/i})).toHaveAttribute("href","/signup");
});

test("pricing and legal routes load",async({page})=>{
  await page.goto("/pricing");
  await expect(page.getByRole("heading",{name:/choose the room your work needs/i})).toBeVisible();
  await page.goto("/terms");
  await expect(page.getByRole("heading",{name:"Terms of service"})).toBeVisible();
});
