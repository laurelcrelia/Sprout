/** Whether this visitor may ask again, so that no one can use up the free daily allowance for everyone. */
export async function withinLimit(limit: RateLimit, request: Request): Promise<boolean> {
  const address = request.headers.get("CF-Connecting-IP");
  if (!address) return true; // Cloudflare always sends it. Only tests don't.
  return (await limit.limit({ key: visitor(address) })).success;
}

/** One home has a huge range of IPv6 addresses, so those count as one visitor by their first half. */
export function visitor(address: string): string {
  if (!address.includes(":")) return address;
  return address.split("::")[0]!.split(":").slice(0, 4).join(":");
}
