/// Public client configuration for the TarazKala Arianet BaaS project.
/// The Anon key is designed for client apps. Database RLS policies protect data.
/// NEVER add a Service Key, Secret Key, or database password here.
class ArianetConfig {
  ArianetConfig._();

  static const String endpoint =
      'https://qwks67lo981vh3m5ns2m.baas.arianet.app';

  static const String anonKey =
      'eyJhbGciOiJFUzI1NiIsImtpZCI6ImtfYWQzN2ZjZDUxZWJjNGRlOSIsInR5cCI6IkpXVCJ9.eyJleHAiOjIxMTMzMzExNTUsImlhdCI6MTc5Nzk3MTE1NSwiaXNzIjoiaHR0cHM6Ly9xd2tzNjdsbzk4MXZoM201bnMybS5iYWFzLmFyaWFuZXQuYXBwL2F1dGgvdjEiLCJyZWYiOiJxd2tzNjdsbzk4MXZoM201bnMybSIsInJvbGUiOiJhbm9uIn0.zFuaJ8RMVDNGdevoR0wxUu9WXLFowehFgT0qEMWcZwch0iwd44UviSt_TrOqVOwLyTIcMlyJy2aLda5UK2Tz-A';
}
