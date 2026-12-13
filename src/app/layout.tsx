import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = { title: { default: "ScopeLedger — Protect your project margins", template: "%s · ScopeLedger" }, description: "Clear scope. Confident approvals. Healthier project margins." };
export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) { return <html lang="en"><body>{children}</body></html>; }
