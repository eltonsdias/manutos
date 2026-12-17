import { createClient } from 'npm:@supabase/supabase-js@2'
const headers = {
  'Access-Control-Allow-Origin':'https://eltonsdias.github.io',
  'Access-Control-Allow-Headers':'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods':'POST, OPTIONS',
  'Cache-Control':'no-store'
}
const reply = (status: string) => Response.json({status},{headers})
Deno.serve(async req => {
  if (req.method==='OPTIONS') return new Response(null,{headers})
  if (req.method!=='POST' || Number(req.headers.get('content-length'))>4096) return reply('invalido')
  try {
    const body=await req.json()
    if (typeof body.email!=='string'||typeof body.codigo!=='string'||typeof body.password!=='string') return reply('invalido')
    const email=body.email.trim().toLowerCase(), codigo=body.codigo.trim(), password=body.password
    if (!email||email.length>254||!codigo||codigo.length>256) return reply('invalido')
    if (password.length<8||new TextEncoder().encode(password).length>72) return reply('senha')
    const digest=await crypto.subtle.digest('SHA-256',new TextEncoder().encode(codigo))
    const hash_codigo=Array.from(new Uint8Array(digest), n=>n.toString(16).padStart(2,'0')).join('')
    const admin=createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
      {auth:{persistSession:false,autoRefreshToken:false,detectSessionInUrl:false}})
    const check=await admin.rpc('clima_validar_primeiro_acesso',{correio:email,hash_codigo})
    if (check.error) return reply('erro')
    if (check.data!=='novo') return reply(check.data==='existente'?'existente':'invalido')
    // O vínculo é concedido somente por clima_operar('ativar') após autenticação.
    const {error}=await admin.auth.admin.createUser({email,password,email_confirm:true})
    if (!error) return reply('criado')
    if (error.code==='weak_password') return reply('senha')
    if (error.code==='email_exists'||error.code==='user_already_exists') return reply('existente')
    return reply('erro')
  } catch {return reply('erro')}
})
