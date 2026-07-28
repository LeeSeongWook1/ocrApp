interface Env {
  AI: Ai;
  SUPABASE_URL: string;
  SUPABASE_PUBLISHABLE_KEY: string;
  GROQ_API_KEY?: string;
}

const prompt = `이 이미지는 한국에서 발행된 영수증이다.
이미지에 실제로 보이는 정보만 읽고 추측하지 마라.
택시나 주차 영수증처럼 주소 또는 장소가 없으면 빈 문자열로 반환하되 실패로 처리하지 마라.
반드시 JSON 하나만 반환하라:
{
  "merchantName": "상호명",
  "businessNumber": "000-00-00000",
  "address": "주소 또는 빈 문자열",
  "paidAt": "YYYY-MM-DDTHH:mm:ss 또는 날짜만 알면 YYYY-MM-DD",
  "total": 0,
  "subtotal": 0,
  "tax": 0,
  "approvalNumber": "",
  "paymentMethod": "",
  "items": [{"name":"","quantity":1,"unitPrice":0,"amount":0}],
  "rawText": "읽은 전체 핵심 텍스트",
  "confidence": 0.0
}`;

function encodeBase64(bytes: Uint8Array): string {
  let binary = "";
  const chunkSize = 0x8000;
  for (let offset = 0; offset < bytes.length; offset += chunkSize) {
    binary += String.fromCharCode(...bytes.subarray(offset, offset + chunkSize));
  }
  return btoa(binary);
}

async function runGroq(
  apiKey: string,
  image: string,
): Promise<Record<string, unknown>> {
  const response = await fetch("https://api.groq.com/openai/v1/chat/completions", {
    method: "POST",
    headers: {
      authorization: `Bearer ${apiKey.trim()}`,
      "content-type": "application/json",
      accept: "application/json",
      "user-agent": "ReceiptFlow-OCR/1.0",
    },
    body: JSON.stringify({
      model: "qwen/qwen3.6-27b",
      messages: [
        {
          role: "user",
          content: [
            { type: "text", text: prompt },
            { type: "image_url", image_url: { url: image } },
          ],
        },
      ],
      response_format: { type: "json_object" },
      temperature: 0,
      max_completion_tokens: 1800,
      reasoning_effort: "none",
    }),
  });
  if (!response.ok) {
    throw new Error(`Groq ${response.status}: ${await response.text()}`);
  }
  const body = (await response.json()) as {
    choices?: { message?: { content?: string } }[];
  };
  const content = body.choices?.[0]?.message?.content ?? "";
  return JSON.parse(content) as Record<string, unknown>;
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method !== "POST") {
      return Response.json({ error: "POST only" }, { status: 405 });
    }

    const authorization = request.headers.get("authorization");
    if (!authorization?.startsWith("Bearer ")) {
      return Response.json({ error: "Unauthorized" }, { status: 401 });
    }

    const authResponse = await fetch(`${env.SUPABASE_URL}/auth/v1/user`, {
      headers: {
        authorization,
        apikey: env.SUPABASE_PUBLISHABLE_KEY,
      },
    });
    if (!authResponse.ok) {
      return Response.json({ error: "Invalid session" }, { status: 401 });
    }

    const contentType = request.headers.get("content-type") ?? "image/jpeg";
    if (!contentType.startsWith("image/")) {
      return Response.json({ error: "Image required" }, { status: 400 });
    }
    const bytes = new Uint8Array(await request.arrayBuffer());
    if (!bytes.length || bytes.length > 10 * 1024 * 1024) {
      return Response.json({ error: "Image size must be 1 byte to 10MB" }, { status: 413 });
    }

    const base64 = encodeBase64(bytes);
    const image = `data:${contentType};base64,${base64}`;

    if (env.GROQ_API_KEY) {
      try {
        return Response.json(await runGroq(env.GROQ_API_KEY, image));
      } catch (error) {
        console.error("Groq OCR failed; using Moondream fallback", error);
      }
    }

    const result = await env.AI.run("@cf/moondream/moondream3.1-9B-A2B", {
      task: "query",
      image,
      question: prompt,
      reasoning: false,
      temperature: 0,
      max_tokens: 1800,
      stream: false,
    });
    const answer = (result as { answer?: string }).answer ?? "";
    const match = answer.match(/\{[\s\S]*\}/);
    if (!match) {
      return Response.json({ error: "Model returned no JSON", raw: answer }, { status: 422 });
    }

    try {
      return Response.json(JSON.parse(match[0]));
    } catch {
      return Response.json({ error: "Invalid model JSON", raw: answer }, { status: 422 });
    }
  },
} satisfies ExportedHandler<Env>;
