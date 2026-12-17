'use client';

import {useState} from 'react';
import {useRouter} from 'next/navigation';
import Image from 'next/image';
import {
 Apple,CalendarDays,ChefHat,Clock3,Home,Leaf,ListChecks,LogOut,Package,
 Plus,Search,Settings,ShoppingBasket,Sparkles,Users
} from 'lucide-react';
import {signOutAction} from '@/app/auth/actions';

export type DashboardMealPreview={
 plannedFor:string;
 mealType:string;
 recipeTitle:string|null;
 recipeImage:string|null;
};
export type DashboardPantryPreview={id:string;ingredientName:string;expiresOn:string};
export type DashboardRecipePreview={
 id:string;title:string;imageUrl:string|null;prepTimeMinutes:number|null;cookTimeMinutes:number|null;
};
type DashboardStats={mealsPlanned:number;weeklyMealSlots:number;savedRecipes:number;pantryItems:number;shoppingItems:number};
type DashboardProps={
 householdName:string;email:string;weekStartDate:string;stats:DashboardStats;
 weeklyMeals:DashboardMealPreview[];expiringSoon:DashboardPantryPreview[];recentRecipes:DashboardRecipePreview[];
};

const navItems=[
 {name:'Overview',icon:Home},
 {name:'Meal planner',icon:CalendarDays},
 {name:'Recipes',icon:ChefHat},
 {name:'Pantry',icon:Package},
 {name:'Shopping list',icon:ShoppingBasket},
 {name:'Household',icon:Users}
] as const;
const mobileNav=[
 {name:'Home',icon:Home},
 {name:'Plan',icon:CalendarDays},
 {name:'Recipes',icon:ChefHat},
 {name:'Pantry',icon:Package},
 {name:'Shopping',icon:ShoppingBasket}
] as const;
const mealTypes=['breakfast','lunch','dinner'] as const;

function addDaysUtc(value:string,days:number){
 const date=new Date(value+"T12:00:00Z");
 date.setUTCDate(date.getUTCDate()+days);
 return date.toISOString().slice(0,10);
}
function dayLabel(value:string,weekday:boolean){
 return new Intl.DateTimeFormat("en-US",{weekday:weekday?"short":undefined,month:"short",day:"numeric",timeZone:"UTC"}).format(new Date(value+"T12:00:00Z"));
}
function weekLabel(start:string){
 return dayLabel(start,false)+" – "+dayLabel(addDaysUtc(start,6),false);
}
function expiryLabel(value:string){
 const today=new Date();
 today.setUTCHours(0,0,0,0);
 const expiry=new Date(value+"T00:00:00Z");
 const delta=Math.round((expiry.getTime()-today.getTime())/86400000);
 if(delta<0)return "Expired";
 if(delta===0)return "Expires today";
 if(delta===1)return "Tomorrow";
 return delta+" days left";
}

export default function Dashboard({householdName,email,weekStartDate,stats,weeklyMeals,expiringSoon,recentRecipes}:DashboardProps){
 const router=useRouter();
 const[active,setActive]=useState('Overview');
 const[notice,setNotice]=useState('');
 const choose=(name:string)=>{
  if(name==='Recipes'){router.push('/recipes');return;}
  if(name==='Meal planner'||name==='Plan'){router.push('/planner');return;}
  if(name==='Pantry'){router.push('/pantry');return;}
  if(name==='Shopping list'||name==='Shopping'){router.push('/shopping');return;}
  if(name==='Household'){router.push('/household');return;}
  setActive(name);
  setNotice('');
 };
 const days=Array.from({length:7},(_,index)=>addDaysUtc(weekStartDate,index));
 const openSlots=Math.max(0,stats.weeklyMealSlots-stats.mealsPlanned);

 return <div className="app-shell">
  <aside className="sidebar">
   <div>
    <div className="brand">Meal<span>Wise</span><div className="sub" style={{fontSize:10,letterSpacing:1,fontWeight:600}}>PLAN BETTER. EAT WELL.</div></div>
    <div className="nav-label">Workspace</div>
    {navItems.map(({name,icon:Icon})=><button key={name} className={`nav-item ${active===name?'active':''}`} onClick={()=>choose(name)}><Icon size={17}/>{name}</button>)}
    <div className="nav-label">Preferences</div>
    <button className="nav-item" onClick={()=>choose('Household')}><Settings size={17}/>Household settings</button>
   </div>
   <div className="profile-mini">
    <div className="avatar">MW</div>
    <div style={{minWidth:0,flex:1}}>
     <div style={{fontSize:11,fontWeight:700,overflow:'hidden',textOverflow:'ellipsis',whiteSpace:'nowrap'}}>{householdName}</div>
     <div className="sub" style={{fontSize:9,overflow:'hidden',textOverflow:'ellipsis',maxWidth:150}}>{email}</div>
     <form action={signOutAction}><button className="signout-button" type="submit"><LogOut size={12}/> Sign out</button></form>
    </div>
   </div>
  </aside>

  <main className="main">
   <div className="mobile-head">
    <div className="brand">Meal<span>Wise</span></div>
    <button className="icon-btn" aria-label="Search recipes" onClick={()=>router.push('/recipes')}><Search size={18}/></button>
   </div>
   <header className="topbar">
    <div>
     <div className="eyebrow">YOUR KITCHEN, AT A GLANCE</div>
     <h1 className="h1">Plan a better week.</h1>
     <div className="sub">Your household kitchen, all in one place.</div>
    </div>
    <button className="primary" onClick={()=>router.push('/planner')}><Sparkles size={14} style={{display:'inline',marginRight:6}}/>Open meal planner</button>
   </header>

   {notice&&<div role="status" style={{background:'#edf4e9',color:'#355d3b',padding:'10px 13px',borderRadius:10,fontSize:11,marginBottom:14,display:'flex',justifyContent:'space-between',gap:12}}>{notice}<button aria-label="Dismiss notice" onClick={()=>setNotice('')}>×</button></div>}

   <section className="grid-stats" aria-label="Live household summary">
    <div className="stat"><div className="stat-top"><span>Meals planned</span><CalendarDays size={16}/></div><div className="stat-value">{stats.mealsPlanned} <span style={{fontSize:12,color:'#899187',fontWeight:500}}>/ {stats.weeklyMealSlots}</span></div><div className="stat-foot">{openSlots} meal slots still open this week</div></div>
    <div className="stat"><div className="stat-top"><span>Saved recipes</span><ChefHat size={16}/></div><div className="stat-value">{stats.savedRecipes}</div><div className="stat-foot">In your household library</div></div>
    <div className="stat"><div className="stat-top"><span>Pantry items</span><Package size={16}/></div><div className="stat-value">{stats.pantryItems}</div><div className="stat-foot">Tracked household items</div></div>
    <div className="stat"><div className="stat-top"><span>Shopping list</span><ShoppingBasket size={16}/></div><div className="stat-value">{stats.shoppingItems}</div><div className="stat-foot">Items left to pick up this week</div></div>
   </section>

   <div className="content-grid">
    <div>
     <section className="panel">
      <div className="panel-head">
       <div><div className="panel-title">Your weekly meal plan</div><div className="sub" style={{fontSize:10,marginTop:4}}>{weekLabel(weekStartDate)}</div></div>
       <button className="link" style={{border:0,background:'none'}} onClick={()=>router.push('/planner')}>Open planner →</button>
      </div>
      <div className="planner-scroll">
       <div className="week-head"><div/>{days.map(day=><div className="day" key={day}>{dayLabel(day,true).split(',')[0].toUpperCase()}<small>{dayLabel(day,false).split(' ')[1]}</small></div>)}</div>
       {mealTypes.map(mealType=><div className="meal-row" key={mealType}>
        <div className="meal-label">{mealType}</div>
        {days.map(day=>{
         const item=weeklyMeals.find(entry=>entry.plannedFor===day&&entry.mealType===mealType);
         return <button type="button" className="meal-cell" key={day} onClick={()=>router.push('/planner')}>
          {item?.recipeImage?<Image src={item.recipeImage} alt="" width={300} height={200} unoptimized/>:<div className="meal-thumb-placeholder"><CalendarDays size={16}/></div>}
          <div className="meal-name">{item?.recipeTitle??"Not planned"}</div>
         </button>;
        })}
       </div>)}
      </div>
     </section>

     <section className="panel">
      <div className="panel-head"><div><div className="panel-title">Quick actions</div><div className="sub" style={{fontSize:10,marginTop:4}}>Keep your kitchen moving</div></div></div>
      <div className="quick-actions">
       <button className="quick" onClick={()=>router.push('/recipes/new')}><span><Plus size={15}/></span>Add a recipe</button>
       <button className="quick" onClick={()=>router.push('/pantry/new')}><span><Package size={15}/></span>Add pantry item</button>
       <button className="quick" onClick={()=>router.push('/shopping')}><span><ListChecks size={15}/></span>Build shopping list</button>
      </div>
     </section>
    </div>

    <div>
     <section className="panel">
      <div className="panel-head">
       <div><div className="panel-title">Expiring soon</div><div className="sub" style={{fontSize:10,marginTop:4}}>Items to use before they go to waste</div></div>
       <Leaf size={17} color="#527b56"/>
      </div>
      {expiringSoon.length===0?<p className="dashboard-empty">No expiring pantry items in the next two weeks.</p>:expiringSoon.map(item=><div className="inventory-row" key={item.id}><span style={{fontWeight:700}}>{item.ingredientName}</span><span className="pill">{expiryLabel(item.expiresOn)}</span></div>)}
      <button className="link" style={{border:0,background:'none',padding:'12px 0 0'}} onClick={()=>choose('Pantry')}>View pantry →</button>
     </section>

     <section className="panel">
      <div className="panel-head">
       <div><div className="panel-title">Recently added recipes</div><div className="sub" style={{fontSize:10,marginTop:4}}>Your household recipe collection</div></div>
       <button className="link" style={{border:0,background:'none'}} onClick={()=>choose('Recipes')}>View all</button>
      </div>
      {recentRecipes.length===0?<p className="dashboard-empty">Your recipe collection is empty. Add a recipe to start planning.</p>:<div className="recipe-list">{recentRecipes.map(recipe=><button type="button" className="recipe dashboard-recipe-button" key={recipe.id} onClick={()=>router.push(`/recipes/${recipe.id}/edit`)}>
       {recipe.imageUrl?<Image src={recipe.imageUrl} alt="" width={150} height={120} unoptimized/>:<div className="recipe-thumb-placeholder"><ChefHat size={17}/></div>}
       <div><div className="recipe-name">{recipe.title}</div><div className="recipe-meta"><Clock3 size={11} style={{display:'inline',verticalAlign:'middle'}}/> {(recipe.prepTimeMinutes??0)+(recipe.cookTimeMinutes??0)} min total</div></div>
      </button>)}</div>}
     </section>

     <section className="panel" style={{background:'#eff4eb',borderColor:'#e5ecdf'}}>
      <div style={{display:'flex',gap:10,alignItems:'center'}}>
       <div style={{background:'white',padding:9,borderRadius:10,color:'#527b56'}}><Apple size={19}/></div>
       <div><div className="panel-title" style={{fontSize:13}}>Small steps, better habits.</div><div className="sub" style={{fontSize:10,marginTop:3}}>Plan meals that fit your life and your goals.</div></div>
      </div>
     </section>
    </div>
   </div>
  </main>

  <nav className="mobile-nav" aria-label="Mobile navigation">
   {mobileNav.map(({icon:Icon,name})=><button key={name} onClick={()=>choose(name)}><span><Icon size={17}/>{name}</span></button>)}
  </nav>
 </div>;
}
