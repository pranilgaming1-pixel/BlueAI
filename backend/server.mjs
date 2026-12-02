import http from "node:http";
import { timingSafeEqual } from "node:crypto";
const PORT = Number(process.env.PORT || 8787);
const HOST = process.env.HOST || "127.0.0.1";
const API_KEY = process.env.OPENAI_API_KEY || "";
const ACCESS_TOKEN = process.env.JARVIS_ACCESS_TOKEN || "";
const MODEL = process.env.OPENAI_MODEL || "gpt-4o-mini";
const requests = new Map();
function send(res,status,data) {
  const body=JSON.stringify(data);
  res.writeHead(status,{"content-type":"application/json; charset=utf-8","content-length":Buffer.byteLength(body),"cache-control":"no-store"});
  res.end(body);
}
function allowedToken(header) {
  if(!ACCESS_TOKEN || !header?.startsWith("Bearer ")) return false;
  const supplied=Buffer.from(header.slice(7)), expected=Buffer.from(ACCESS_TOKEN);
  return supplied.length===expected.length && timingSafeEqual(supplied,expected);
}
function withinRateLimit(ip) {
  const now=Date.now(), recent=(requests.get(ip)||[]).filter(time=>now-time<60000);
  if(recent.length>=12) return false;
  recent.push(now); requests.set(ip,recent); return true;
}
async function readJson(req) {
  let raw="";
  for await(const chunk of req) { raw+=chunk; if(Buffer.byteLength(raw)>6000000) throw new Error("Request body too large."); }
  return JSON.parse(raw||"{}");
}
const server=http.createServer(async(req,res)=>{
  if(req.method==="GET"&&req.url==="/health") return send(res,200,{ok:true,service:"jarvis-backend"});
  if(req.method!=="POST"||req.url!=="/chat") return send(res,404,{error:"Not found."});
  if(!allowedToken(req.headers.authorization)) return send(res,401,{error:"Backend access was not authorised."});
  const ip=req.socket.remoteAddress||"unknown";
  if(!withinRateLimit(ip)) return send(res,429,{error:"Too many requests. Please wait a minute."});
  if(!API_KEY) return send(res,503,{error:"The server administrator has not configured the AI provider."});
  try {
    const input=await readJson(req);
    if(!Array.isArray(input.messages)||input.messages.length===0||input.messages.length>24) return send(res,400,{error:"Provide between 1 and 24 conversation messages."});
    const messages=input.messages.map(item=>{
      if(!item||!["user","assistant"].includes(item.role)||typeof item.content!=="string"||item.content.length>6000) throw new Error("A conversation message is invalid or too long.");
      return {role:item.role,content:item.content};
    });
    if(input.imageDataUri!==undefined) {
      if(typeof input.imageDataUri!=="string"||input.imageDataUri.length>5600000||!/^data:image\/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$/.test(input.imageDataUri))
        return send(res,400,{error:"The image must be a JPG, PNG or WEBP smaller than 4 MB."});
      const last=messages[messages.length-1];
      if(last.role!=="user") return send(res,400,{error:"An image must be attached to a user message."});
      last.content=[{type:"text",text:last.content.replace(" [Image attached]","")||"Please analyse this image."},{type:"image_url",image_url:{url:input.imageDataUri,detail:"auto"}}];
    }
    messages.unshift({role:"system",content:"You are J.A.R.V.I.S., a thoughtful personal AI assistant. Address the user as Sir when natural. Use clear British English. Be accurate and concise. When an image is supplied, describe only what is visible and distinguish observation from uncertainty. Never claim to have performed actions you did not perform. You cannot control the Android device unless an explicit app tool exists."});
    const upstream=await fetch("https://api.openai.com/v1/chat/completions",{
      method:"POST",headers:{authorization:`Bearer ${API_KEY}`,"content-type":"application/json"},
      body:JSON.stringify({model:MODEL,messages,temperature:0.7,max_tokens:1200}),signal:AbortSignal.timeout(65000)
    });
    const data=await upstream.json();
    if(!upstream.ok) return send(res,upstream.status,{error:data?.error?.message||`AI provider returned HTTP ${upstream.status}.`});
    const reply=data?.choices?.[0]?.message?.content;
    if(typeof reply!=="string"||!reply.trim()) return send(res,502,{error:"The AI provider returned an empty response."});
    return send(res,200,{reply});
  } catch(error) { return send(res,400,{error:error instanceof Error?error.message:"Unexpected server error."}); }
});
server.listen(PORT,HOST,()=>{console.log(`J.A.R.V.I.S. backend listening on http://${HOST}:${PORT}`);if(!API_KEY)console.warn("OPENAI_API_KEY is not configured.");if(!ACCESS_TOKEN)console.warn("JARVIS_ACCESS_TOKEN is not configured; /chat requests will be rejected.");});
