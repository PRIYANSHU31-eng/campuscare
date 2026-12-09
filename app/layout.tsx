import type { Metadata } from "next";
import "./globals.css";
import "./product.css";
import "./redesign.css";
import "./room.css";

export const metadata: Metadata = {
  title: "CampusCare",
  description: "Report facility problems on campus or at work, and follow the repair until it is fixed. Now piloting at BMSIT.",
  icons: {
    icon: "/favicon.svg",
    shortcut: "/favicon.svg",
  },
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    // The theme attribute is set by the script below before React loads, so the server markup cannot match it.
    <html lang="en" suppressHydrationWarning>
      <head>
        <link rel="preconnect" href="https://fonts.googleapis.com" />
        <link rel="preconnect" href="https://fonts.gstatic.com" crossOrigin="anonymous" />
        {/* The root layout wraps every screen, so the faces load once for all of them: Host Grotesk to read, Atkinson Hyperlegible Mono for ids and times, Red Hat Display for the logo's name. Both themes use them, so switching never resizes the text. */}
        {/* eslint-disable-next-line @next/next/no-page-custom-font */}
        <link href="https://fonts.googleapis.com/css2?family=Host+Grotesk:wght@400;500;600;700&family=Atkinson+Hyperlegible+Mono:wght@400;500&family=Red+Hat+Display:wght@700;900&display=swap" rel="stylesheet" />
        {/* Apply the saved light or dark choice before the first paint, so the page never flashes the wrong theme. */}
        <script dangerouslySetInnerHTML={{__html: "try{if(localStorage.getItem('campuscare-theme')==='dark')document.documentElement.dataset.theme='dark'}catch(e){}"}} />
      </head>
      <body className="antialiased">{children}</body>
    </html>
  );
}
