import type { Metadata, Viewport } from "next";
import "./globals.css";
export const metadata: Metadata = { title: "MealWise — Plan better. Eat well.", description: "A practical meal planning workspace for households and nutrition-minded people.", applicationName: "MealWise", appleWebApp: { capable: true, statusBarStyle: "default", title: "MealWise" } };
export const viewport: Viewport = { themeColor: "#f7f8f5", width: "device-width", initialScale: 1 };
export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) { return <html lang="en"><body>{children}</body></html>; }
