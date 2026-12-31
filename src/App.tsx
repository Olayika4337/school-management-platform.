import { useMemo, useState } from "react";
import { Activity, Bell, BookOpen, Bus, CalendarDays, CheckCircle2, ChevronDown, ChevronRight, ClipboardList, GraduationCap, LayoutDashboard, Menu, MessageCircle, Search, Settings, ShieldCheck, Sparkles, Wallet, X, Users, TrendingUp, Clock3, FileText, Library, Boxes, UserRound, CircleHelp } from "lucide-react";

type Role = "Parent" | "Pupil" | "Teacher" | "Management" | "Owner";
const nav = [
  { label: "Overview", icon: LayoutDashboard },
  { label: "Attendance", icon: CheckCircle2 },
  { label: "Homework", icon: BookOpen },
  { label: "Results", icon: GraduationCap },
  { label: "Timetable", icon: CalendarDays },
  { label: "Messages", icon: MessageCircle },
  { label: "Fees & payments", icon: Wallet },
  { label: "Transport", icon: Bus },
];
const roleCopy: Record<Role, { title: string; subtitle: string }> = {
  Parent: { title: "Good morning, Amara's family", subtitle: "Here's what is happening with your child today." },
  Pupil: { title: "Ready for a brilliant day, Amara?", subtitle: "Small steps make big progress. Let's see what's on today." },
  Teacher: { title: "Good morning, Mrs. Bello", subtitle: "Your classes and tasks for today are ready." },
  Management: { title: "School overview", subtitle: "A clear view of today's school operations." },
  Owner: { title: "Good morning, School Owner", subtitle: "Your school at a glance. Review performance and key activity." },
};
const tasks = [
  { subject: "Mathematics", task: "Fractions practice", due: "Today · 2:00 PM", tag: "Due today", tone: "orange" },
  { subject: "Basic Science", task: "Plants around us", due: "Tomorrow · 10:00 AM", tag: "In progress", tone: "teal" },
  { subject: "English", task: "Reading journal", due: "Friday · 12:00 PM", tag: "New", tone: "purple" },
];
function App() {
  const [role, setRole] = useState<Role>("Parent");
  const [active, setActive] = useState("Overview");
  const [child, setChild] = useState("Amara Okafor");
  const [childMenu, setChildMenu] = useState(false);
  const [mobileNav, setMobileNav] = useState(false);
  const [noticeOpen, setNoticeOpen] = useState(false);
  const [query, setQuery] = useState("");
  const copy = roleCopy[role];
  const initials = child.split(" ").map(s => s[0]).join("");
  const filteredTasks = useMemo(() => tasks.filter(t => (t.subject + t.task).toLowerCase().includes(query.toLowerCase())), [query]);
  const isStaff = ["Teacher", "Management", "Owner"].includes(role);
  const moduleItems: Record<string, string[]> = { "Attendance": ["Morning attendance register", "Class attendance summary", "Late arrivals and follow-up"], "Homework": ["Fractions practice · Mathematics", "Plants around us · Basic Science", "Reading journal · English"], "Results": ["Continuous assessment", "Term examination results", "Report card preparation"], "Timetable": ["Monday · Mathematics · 8:00 AM", "Monday · English · 9:00 AM", "Monday · Basic Science · 10:30 AM"], "Messages": ["Class 4B parent updates", "Message from Mrs. Bello", "School announcements"], "Fees & payments": ["Tuition fee · Invoice demo", "Development levy · Invoice demo", "Payment history · Demo only"], "Transport": ["Assigned bus · Not connected to GPS", "Route and pickup information", "Transport office contact"], "Students & families": ["Student directory · Demo records", "Verified parent/guardian links", "Admissions and enrolment"], "Staff & classes": ["Teacher assignments", "Class and arm setup", "Staff directory"], "Library": ["Library catalogue", "Borrowing register", "Overdue items"], "Inventory": ["Stock overview", "Issue and return register", "Asset records"], "Reports": ["Attendance report", "Academic performance summary", "Finance summary · Demo"], "Help centre": ["Getting started guide", "Contact school administrator", "Account and access help"] };
  const roleNav = role === "Pupil" ? nav.filter(n => ["Overview", "Homework", "Results", "Timetable", "Messages"].includes(n.label)) : role === "Teacher" ? nav.filter(n => ["Overview", "Attendance", "Homework", "Results", "Timetable", "Messages"].includes(n.label)) : nav;
  return <div className="app-shell">
    <aside className={mobileNav ? "sidebar open" : "sidebar"}>
      <div className="brand"><div className="brand-mark"><GraduationCap size={23}/></div><span>school<span className="brand-sun">space</span></span><button className="icon-btn close-nav" onClick={() => setMobileNav(false)} aria-label="Close menu"><X/></button></div>
      <div className="school-switch"><div className="school-avatar">G</div><div><b>Greenfield Academy</b><small>Primary School</small></div><ChevronDown size={15}/></div>
      <div className="nav-label">WORKSPACE</div>
      <nav>{roleNav.map(item => <button key={item.label} onClick={() => {setActive(item.label);setMobileNav(false)}} className={active === item.label ? "nav-item active" : "nav-item"}><item.icon size={18}/><span>{item.label}</span>{item.label === "Messages" && <i className="nav-dot"/>}</button>)}</nav>
      {isStaff && <><div className="nav-label extra-label">SCHOOL TOOLS</div><nav>{[{label:"Students & families",icon:Users},{label:"Staff & classes",icon:ClipboardList},{label:"Library",icon:Library},{label:"Inventory",icon:Boxes},{label:"Reports",icon:FileText}].map(item=><button className="nav-item" key={item.label} onClick={()=>setActive(item.label)}><item.icon size={18}/><span>{item.label}</span></button>)}</nav></>}
      <div className="sidebar-bottom"><div className="help-card"><div className="help-icon"><CircleHelp size={17}/></div><b>Need a hand?</b><p>We're here to help you find your way.</p><button onClick={()=>setActive("Help centre")}>Visit help centre <ChevronRight size={14}/></button></div><button className="nav-item"><Settings size={18}/><span>Settings</span></button><div className="profile-mini"><div className="avatar avatar-small">{role === "Pupil" ? "AO" : "CO"}</div><div><b>{role === "Pupil" ? "Amara Okafor" : "Chika Okafor"}</b><small>{role} account · Demo</small></div><ChevronDown size={15}/></div></div>
    </aside>
    <main className="main-area">
      <header className="topbar"><button className="icon-btn menu-btn" onClick={()=>setMobileNav(true)} aria-label="Open menu"><Menu/></button><div className="breadcrumb">Greenfield Academy <ChevronRight size={14}/> <b>{active}</b></div><div className="top-actions"><label className="search-box"><Search size={16}/><input placeholder="Search anything..." value={query} onChange={e=>setQuery(e.target.value)}/><kbd>⌘ K</kbd></label><button className="icon-btn notification-btn" onClick={()=>setNoticeOpen(!noticeOpen)} aria-label="Notifications"><Bell size={19}/><i/></button><div className="avatar">CO</div></div></header>
      {noticeOpen && <div className="notice-pop"><b>You're all caught up!</b><p>New school updates will appear here.</p></div>}
      <div className="content">
        <div className="welcome-row"><div><div className="eyebrow"><span className="eyebrow-dot"/> TUESDAY, 14 OCTOBER 2025</div><h1>{copy.title}</h1><p>{copy.subtitle}</p></div><div className="role-select"><span>Viewing as</span><select value={role} onChange={e=>{setRole(e.target.value as Role);setActive("Overview")}}>{(["Parent","Pupil","Teacher","Management","Owner"] as Role[]).map(r=><option key={r}>{r}</option>)}</select></div></div>
        {role === "Parent" && <div className="child-switch-wrap"><button className="child-switch" onClick={()=>setChildMenu(!childMenu)}><div className="avatar child-avatar">{initials}</div><div><small>CHILD PROFILE</small><b>{child}</b><span>Primary 4 · Blue</span></div><ChevronDown size={17}/></button>{childMenu && <div className="child-menu">{["Amara Okafor","Daniel Okafor"].map(c=><button key={c} onClick={()=>{setChild(c);setChildMenu(false)}}>{c}{child===c&&<CheckCircle2 size={15}/>}</button>)}</div>}</div>}
        <section className="hero-panel"><div className="hero-copy"><span className="hero-kicker"><Sparkles size={14}/> {role === "Pupil" ? "YOUR LEARNING JOURNEY" : "A LITTLE PROGRESS EVERY DAY"}</span><h2>{role === "Pupil" ? <>You're doing<br/><em>great things!</em></> : <>Learning grows<br/>when we <em>connect.</em></>}</h2><p>{role === "Pupil" ? "Your next challenge is waiting. Keep exploring, asking and discovering." : "Stay connected to the little moments that make a big difference."}</p><button className="primary-btn" onClick={()=>setActive(role==="Pupil"?"Homework":"Results")}>{role === "Pupil" ? "Explore learning" : "View latest report"} <ChevronRight size={16}/></button><div className="hero-doodle">↗</div></div><div className="hero-art"><div className="art-sun"/><div className="art-shape shape-one"/><div className="art-shape shape-two"/><div className="book-stack"><div className="book book-a"/><div className="book book-b"/><div className="book book-c"/></div><div className="art-student">✦</div><span className="art-caption">Curious minds<br/>grow here</span></div></section>
        {active !== "Overview" && <section className="module-workspace"><div className="module-intro"><span className="eyebrow"><span className="eyebrow-dot"/> SCHOOLSPACE WORKSPACE</span><h2>{active}</h2><p>Tools and information available in this {role.toLowerCase()} demo view.</p></div><div className="module-tools"><label className="module-search"><Search size={16}/><input placeholder={`Search ${active.toLowerCase()}...`} value={query} onChange={e=>setQuery(e.target.value)}/></label><span className="demo-chip">DEMO CONTENT</span></div><div className="module-list">{(moduleItems[active] || ["Overview and key information", "Records and activity", "Settings and support"]).filter(x=>x.toLowerCase().includes(query.toLowerCase())).map((item,i)=><article className="module-row" key={item}><div className="module-row-icon"><FileText size={18}/></div><div><b>{item}</b><small>{active==="Transport" && i===0 ? "Live vehicle location is not connected." : "Sample information shown for interface preview."}</small></div><span className="module-status">{active==="Transport" && i===0 ? "Not connected" : "View demo"}</span><ChevronRight size={17}/></article>)}</div><p className="module-footnote"><ShieldCheck size={15}/> Access to real records will be controlled by verified accounts and school-specific permissions.</p></section>}
        <div className="section-heading"><div><h2>{role==="Pupil"?"Your day at a glance":"Today at a glance"}</h2><p>Here's a quick look at the important things.</p></div><button className="text-btn" onClick={()=>setActive("Timetable")}>See timetable <ChevronRight size={15}/></button></div>
        <section className="stats-grid">{(role==="Owner"||role==="Management" ? [{label:"Enrolled pupils",value:"486",change:"+12 this term",icon:Users},{label:"Staff members",value:"38",change:"Across 3 divisions",icon:GraduationCap},{label:"Fees collected",value:"₦8.4m",change:"Demo summary",icon:Wallet},{label:"Attendance today",value:"94%",change:"School-wide",icon:Activity}] : [{label:"Attendance",value:"Present",change:"Checked in at 7:42 AM",icon:CheckCircle2},{label:"Homework",value:"3 tasks",change:"1 due today",icon:BookOpen},{label:"Next lesson",value:"10:30 AM",change:"Basic Science",icon:Clock3},{label:"Class progress",value:"On track",change:"A good week so far",icon:TrendingUp}]).map((s,i)=><div className="stat-card" key={s.label}><div className={"stat-icon stat-"+i}><s.icon size={19}/></div><span>{s.label}</span><b>{s.value}</b><small>{s.change}</small></div>)}</section>
        <div className="lower-grid"><section className="panel tasks-panel"><div className="panel-head"><div><h3>{role==="Pupil"?"Your learning tasks":"Homework & learning"}</h3><p>Keep your learning moving forward.</p></div><button className="round-arrow" onClick={()=>setActive("Homework")}><ChevronRight size={17}/></button></div><div className="task-list">{filteredTasks.map((t,i)=><div className="task-row" key={t.task}><div className={"subject-icon "+t.tone}>{t.subject==="Mathematics"?"∑":t.subject==="Basic Science"?"⚗":"Aa"}</div><div className="task-main"><b>{t.task}</b><span>{t.subject} · {t.due}</span></div><span className={"tag "+t.tone}>{t.tag}</span></div>)}</div></section>
        <section className="panel schedule-panel"><div className="panel-head"><div><h3>Coming up</h3><p>Things to look forward to.</p></div><CalendarDays size={19} className="muted-icon"/></div><div className="event"><div className="date-tile"><b>16</b><span>OCT</span></div><div><b>Reading circle</b><span>Thursday · School library</span></div></div><div className="event"><div className="date-tile yellow"><b>18</b><span>OCT</span></div><div><b>Inter-house sports</b><span>Saturday · School field</span></div></div><div className="event"><div className="date-tile teal"><b>21</b><span>OCT</span></div><div><b>Mid-term assessments</b><span>Tuesday · Classrooms</span></div></div></section></div>
        <section className="bottom-note"><div className="note-star">✳</div><div><b>A kind word can make someone's day.</b><p>Celebrate effort, curiosity and the courage to keep learning.</p></div><span className="note-scribble">~</span></section>
        <footer>© 2025 SchoolSpace <span>Made for brighter school days <span className="footer-heart">♥</span></span><span className="demo-label">DEMO DATA · NOT A LIVE SCHOOL ACCOUNT</span></footer>
      </div>
    </main>
  </div>;
}
export default App;