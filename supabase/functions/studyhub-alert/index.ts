import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, apikey, content-type", "Access-Control-Allow-Methods": "POST, OPTIONS" };
Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return Response.json({ error: "Method not allowed" }, { status: 405, headers: cors });
  try {
    const url=Deno.env.get("SUPABASE_URL"), anon=Deno.env.get("SUPABASE_ANON_KEY"), bot=Deno.env.get("TELEGRAM_BOT_TOKEN"), chat=Deno.env.get("TELEGRAM_CHAT_ID");
    if(!url||!anon||!bot||!chat) return Response.json({error:"Telegram alert service is not configured yet."},{status:503,headers:cors});
    const authorization=req.headers.get("Authorization")||"";
    if(!authorization.startsWith("Bearer ")) return Response.json({error:"Sign in before sending an alert."},{status:401,headers:cors});
    const supabase=createClient(url,anon,{global:{headers:{Authorization:authorization}}});
    const {data:{user},error}=await supabase.auth.getUser();
    if(error||!user) return Response.json({error:"Your session could not be verified."},{status:401,headers:cors});
    const body=await req.json(), allowed=new Set(["error","bug","content","idea","other","question_report"]);
    const kind=allowed.has(String(body.kind))?String(body.kind):"other", message=String(body.message||"").slice(0,1200), details=String(body.details||"").slice(0,1800);
    const page=String(body.page||"unknown").slice(0,80), version=String(body.version||"unknown").slice(0,30);
    if(!message)return Response.json({error:"A report message is required."},{status:400,headers:cors});
    const safe=(s:string)=>s.replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;");
    const text=["<b>Study Hub alert</b>","<b>Type:</b> "+safe(kind),"<b>User:</b> "+safe(user.email||user.id),"<b>Page:</b> "+safe(page),"<b>Version:</b> "+safe(version),"<b>Message:</b> "+safe(message),details?"<b>Details:</b> "+safe(details):""].filter(Boolean).join("\n");
    const sent=await fetch("https://api.telegram.org/bot"+bot+"/sendMessage",{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({chat_id:chat,text,parse_mode:"HTML",disable_web_page_preview:true})});
    const result=await sent.json();if(!sent.ok||!result.ok)return Response.json({error:"Telegram could not deliver the alert."},{status:502,headers:cors});
    return Response.json({sent:true},{headers:cors});
  } catch { return Response.json({error:"Unable to send administrator alert."},{status:500,headers:cors}); }
});
