import { AppShell } from "@/components/app-shell";
import { getWorkspace } from "@/lib/workspace";
export default async function WorkspaceLayout({ children }: Readonly<{ children: React.ReactNode }>) { const { user, organizationName } = await getWorkspace(); return <AppShell organization={organizationName} email={user.email}>{children}</AppShell>; }
