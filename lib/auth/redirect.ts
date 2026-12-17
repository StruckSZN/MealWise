/**
 * Accept only same-origin application paths for post-auth redirects.
 * A blank or invalid value is handled by the caller's safe fallback.
 */
export function getSafeReturnPath(value: unknown, fallback = "/"): string {
  if (typeof value !== "string" || value.length === 0 || value.length > 2048) {
    return fallback;
  }
  if (!value.startsWith("/") || value.startsWith("//") || value.includes("\\") || /[\u0000-\u001f\u007f]/.test(value)) {
    return fallback;
  }

  try {
    const destination = new URL(value, "https://mealwise.invalid");
    if (destination.origin !== "https://mealwise.invalid") return fallback;
    return destination.pathname + destination.search + destination.hash;
  } catch {
    return fallback;
  }
}
