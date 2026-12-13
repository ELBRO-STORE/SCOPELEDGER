import Link from "next/link";
import { FileText } from "lucide-react";
import { getWorkspace } from "@/lib/workspace";
type ScopeLibraryRow = { project: { id: string; name: string; clients: { name: string } | null } | null; version: number; current: boolean; approved: boolean; title: string; createdAt: string };

export default async function ScopeLibraryPage() {
  const { supabase, organizationId } = await getWorkspace();
  const { data, error } = await supabase.from("scope_documents")
    .select("current_version,projects(id,name,clients(name)),scope_versions(id,version,title,created_at,scope_approvals(status,signer_name,decided_at))")
    .eq("organization_id", organizationId ?? "")
    .order("created_at", { ascending: false, referencedTable: "scope_versions" });
  const rows: ScopeLibraryRow[] = (data ?? []).flatMap((doc) => {
    const project = doc.projects as unknown as ScopeLibraryRow["project"];
    const versions = doc.scope_versions as unknown as Array<{
      id: string; version: number; title: string; created_at: string;
      scope_approvals: Array<{ status: string; signer_name: string; decided_at: string }>;
    }>;
    return versions.map((version) => ({
      project,
      version: version.version,
      current: version.version === doc.current_version,
      approved: version.scope_approvals.some((approval) => approval.status === "approved"),
      title: version.title,
      createdAt: version.created_at,
    }));
  }).sort((a, b) => b.createdAt.localeCompare(a.createdAt));

  return <div className="content"><div className="eyebrow">Scope management</div><h1 className="page-title">Scope library</h1><p className="muted">Find scope versions and their approval status across your projects.</p><section className="card" style={{ marginTop: 24 }}><div className="section-head"><h2>{rows.length} scope versions</h2></div>{error ? <p role="alert" style={{ padding: 20 }}>Unable to load scopes.</p> : rows.length ? <div style={{ overflowX: "auto" }}><table className="table"><thead><tr><th>Scope</th><th>Project</th><th>Client</th><th>Version</th><th>Status</th><th>Created</th></tr></thead><tbody>{rows.map((row, index) => <tr key={`${row.project?.id}-${index}`}><td><Link href={`/app/projects/${row.project?.id}`} style={{ fontWeight: 650 }}>{row.title}</Link></td><td>{row.project?.name ?? "-"}</td><td>{row.project?.clients?.name ?? "-"}</td><td>v{row.version}{row.current ? " · current" : ""}</td><td><span className={`badge ${row.approved ? "badge-green" : "badge-amber"}`}>{row.approved ? "Approved" : "Draft"}</span></td><td>{new Date(row.createdAt).toLocaleDateString()}</td></tr>)}</tbody></table></div> : <div style={{ padding: 42, textAlign: "center" }}><FileText size={24} color="#176b4d"/><p className="muted">Create a scope from a project to build your library.</p><Link className="btn" href="/app/projects">View projects</Link></div>}</section></div>;
}
