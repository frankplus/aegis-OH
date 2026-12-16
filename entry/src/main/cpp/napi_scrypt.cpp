/*
 * The NAPI module over scrypt.c: `scrypt(password, salt, n, r, p, dkLen)` -> ArrayBuffer.
 *
 * The ArkTS side (model/NativeScrypt.ets) calls this for the vault's key derivation and falls back to
 * its own ArkTS scrypt when the library cannot be loaded (the local unit tests run off the device).
 */
#include "napi/native_api.h"

#include "scrypt.h"

#include <stdint.h>
#include <stdlib.h>
#include <string.h>

static bool get_buffer(napi_env env, napi_value value, const uint8_t **data, size_t *length) {
  bool is_buffer = false;
  if (napi_is_arraybuffer(env, value, &is_buffer) != napi_ok || !is_buffer) {
    return false;
  }
  void *raw = NULL;
  if (napi_get_arraybuffer_info(env, value, &raw, length) != napi_ok) {
    return false;
  }
  // A zero-length ArrayBuffer may hand back a NULL data pointer; that is not an error.
  static const uint8_t empty = 0;
  *data = raw == NULL ? &empty : (const uint8_t *) raw;
  return true;
}

static bool get_u32(napi_env env, napi_value value, uint32_t *out) {
  return napi_get_value_uint32(env, value, out) == napi_ok;
}

/** scrypt(password: ArrayBuffer, salt: ArrayBuffer, n: number, r: number, p: number, dkLen: number): ArrayBuffer */
static napi_value Scrypt(napi_env env, napi_callback_info info) {
  size_t argc = 6;
  napi_value args[6] = { nullptr };
  if (napi_get_cb_info(env, info, &argc, args, nullptr, nullptr) != napi_ok || argc < 6) {
    napi_throw_type_error(env, nullptr, "scrypt expects 6 arguments");
    return nullptr;
  }
  size_t password_len = 0;
  size_t salt_len = 0;
  const uint8_t *password = NULL;
  const uint8_t *salt = NULL;
  uint32_t n = 0;
  uint32_t r = 0;
  uint32_t p = 0;
  uint32_t dk_len = 0;
  if (!get_buffer(env, args[0], &password, &password_len) || !get_buffer(env, args[1], &salt, &salt_len) ||
      !get_u32(env, args[2], &n) || !get_u32(env, args[3], &r) || !get_u32(env, args[4], &p) ||
      !get_u32(env, args[5], &dk_len)) {
    napi_throw_type_error(env, nullptr, "scrypt expects two ArrayBuffers and four numbers");
    return nullptr;
  }

  void *result = NULL;
  napi_value buffer = nullptr;
  if (napi_create_arraybuffer(env, dk_len, &result, &buffer) != napi_ok || result == NULL) {
    napi_throw_error(env, nullptr, "scrypt could not allocate its output");
    return nullptr;
  }
  if (scrypt_kdf(password, password_len, salt, salt_len, n, r, p, (uint8_t *) result, dk_len) != 0) {
    napi_throw_error(env, nullptr, "scrypt failed: the parameters are not usable");
    return nullptr;
  }
  return buffer;
}

EXTERN_C_START
static napi_value Init(napi_env env, napi_value exports) {
  napi_property_descriptor desc[] = {
    { "scrypt", nullptr, Scrypt, nullptr, nullptr, nullptr, napi_default, nullptr },
  };
  napi_define_properties(env, exports, sizeof(desc) / sizeof(desc[0]), desc);
  return exports;
}
EXTERN_C_END

static napi_module scryptModule = {
  .nm_version = 1,
  .nm_flags = 0,
  .nm_filename = nullptr,
  .nm_register_func = Init,
  .nm_modname = "scrypt",
  .nm_priv = nullptr,
  .reserved = { 0 },
};

extern "C" __attribute__((constructor)) void RegisterScryptModule(void) {
  napi_module_register(&scryptModule);
}
