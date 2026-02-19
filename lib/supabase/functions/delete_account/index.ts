// supabase/functions/delete_account/index.ts
//
// Deletes all user data in the correct order:
//   1. Storage objects in avatars/{userId}/
//   2. auth.users row (cascades to profiles row automatically)
//
// Deployed via: supabase functions deploy delete_account
//
// Requires the service role key — NEVER put this key in the Flutter app.
// The client calls this function with its regular JWT; the function runs
// with elevated privileges server-side.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

Deno.serve(async (req: Request) => {
  // Handle CORS preflight
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    // ── Verify the caller is authenticated ──────────────────────
    const authHeader = req.headers.get('Authorization')
    if (!authHeader) {
      return new Response(
        JSON.stringify({ error: 'Missing authorization header.' }),
        { status: 401, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
      )
    }

    // Regular client — used only to verify the JWT and extract the user id.
    const userClient = createClient(
      Deno.env.get('SUPABASE_URL')!,
      Deno.env.get('SUPABASE_ANON_KEY')!,
      { global: { headers: { Authorization: authHeader } } }
    )

    const { data: { user }, error: userError } = await userClient.auth.getUser()
    if (userError || !user) {
      return new Response(
        JSON.stringify({ error: 'Unauthenticated.' }),
        { status: 401, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
      )
    }

    // ── Admin client — elevated privileges ──────────────────────
    const adminClient = createClient(
      Deno.env.get('SUPABASE_URL')!,
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
    )

    // ── Step 1: Delete avatar from storage ──────────────────────
    // List all objects under avatars/{userId}/ and delete them.
    // This prevents orphaned storage files after the user row is deleted.
    const { data: files, error: listError } = await adminClient.storage
      .from('avatars')
      .list(user.id)

    if (listError) {
      console.error('Storage list error:', listError)
      // Non-fatal — proceed with user deletion even if no files found.
    }

    if (files && files.length > 0) {
      const paths = files.map((f) => `${user.id}/${f.name}`)
      const { error: deleteStorageError } = await adminClient.storage
        .from('avatars')
        .remove(paths)

      if (deleteStorageError) {
        console.error('Storage delete error:', deleteStorageError)
        // Non-fatal — log and proceed. A cleanup job can handle orphans.
      }
    }

    // ── Step 2: Delete the auth user ────────────────────────────
    // ON DELETE CASCADE on profiles.id handles the profiles row automatically.
    const { error: deleteUserError } = await adminClient.auth.admin.deleteUser(user.id)

    if (deleteUserError) {
      return new Response(
        JSON.stringify({ error: 'Failed to delete account. Please try again.' }),
        { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
      )
    }

    return new Response(
      JSON.stringify({ message: 'Account deleted successfully.' }),
      { status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )

  } catch (error) {
    console.error('Unexpected error:', error)
    return new Response(
      JSON.stringify({ error: 'An unexpected error occurred.' }),
      { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }
})