// Data dari Supabase: Project Settings > API Keys (publishable) dan Data API (Project URL).
// Dua nilai ini memang dipasang di halaman web dan boleh terlihat publik:
// keamanan data dijaga oleh fungsi di supabase.sql (cek password + sesi).
// Jangan pernah menaruh secret key (sb_secret_...) / service_role di sini.
window.JK_CONFIG = {
  url: 'https://flspdrpbfpfalcgkselg.supabase.co',
  key: 'sb_publishable_E7gEBNMaFvvd_vH8XFuFKA_L1-F67h8'
};
