// Serves https://dl.sanketsaurav.com/<project>/<file> from that project's own
// R2 bucket. One bucket per project is what lets each project's release
// workflow hold a credential that can't touch another project's downloads:
// R2 API tokens can be limited to a bucket, but not to a path inside one.
//
// A project is an R2 binding in wrangler.toml, named after it in upper case.

const PATH = /^\/([a-z][a-z0-9-]*)\/(.+)$/;

export default {
  async fetch(request, env) {
    if (request.method !== "GET" && request.method !== "HEAD") {
      return new Response("Method not allowed\n", { status: 405, headers: { Allow: "GET, HEAD" } });
    }

    const match = PATH.exec(new URL(request.url).pathname);
    const name = match?.[1].toUpperCase().replaceAll("-", "_");
    if (!match || !Object.hasOwn(env, name)) return notFound();
    const bucket = env[name];
    const key = match[2];

    if (request.method === "HEAD") {
      const object = await bucket.head(key);
      if (!object) return notFound();
      const headers = headersFor(object);
      headers.set("Content-Length", object.size);
      return new Response(null, { headers });
    }

    const object = await bucket.get(key, { range: request.headers, onlyIf: request.headers });
    if (!object) return notFound();

    const headers = headersFor(object);
    // No body: an If-None-Match or similar condition said not to send it.
    if (!object.body) {
      const revalidating = request.headers.has("If-None-Match") || request.headers.has("If-Modified-Since");
      return new Response(null, { status: revalidating ? 304 : 412, headers });
    }
    if (request.headers.has("Range") && object.range) {
      const { offset = 0, length = object.size - offset } = object.range;
      if (length < object.size) {
        headers.set("Content-Range", `bytes ${offset}-${offset + length - 1}/${object.size}`);
        headers.set("Content-Length", length);
        return new Response(object.body, { status: 206, headers });
      }
    }
    headers.set("Content-Length", object.size);
    return new Response(object.body, { headers });
  },
};

function headersFor(object) {
  const headers = new Headers();
  object.writeHttpMetadata(headers); // Content-Type and Cache-Control, as uploaded
  headers.set("ETag", object.httpEtag);
  headers.set("Last-Modified", object.uploaded.toUTCString());
  headers.set("Accept-Ranges", "bytes");
  headers.set("X-Content-Type-Options", "nosniff");
  return headers;
}

function notFound() {
  return new Response("Not found\n", { status: 404, headers: { "Cache-Control": "no-store" } });
}
