"use client";

import Link from "next/link";
import {usePathname} from "next/navigation";
import {House} from "lucide-react";

const workspaceRoutes=["/planner","/recipes","/pantry","/shopping","/household"];

export default function AppHomeButton(){
 const pathname=usePathname();
 const visible=workspaceRoutes.some((route)=>pathname===route||pathname.startsWith(route+"/"));

 if(!visible)return null;

 return (
  <Link href="/" className="app-home-button" aria-label="Return to MealWise overview">
   <House size={17} aria-hidden="true"/>
   <span>Back to Overview</span>
  </Link>
 );
}
