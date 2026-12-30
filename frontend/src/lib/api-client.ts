import { useAuthStore } from "@/store/auth-store";

export class ApiError extends Error {
  readonly status: number;
  readonly code: string;
  readonly details?: unknown;

  constructor(
    status: number,
    code: string,
    message: string,
    details?: unknown
  ) {
    super(message);
    this.name = "ApiError";
    this.status = status;
    this.code = code;
    this.details = details;
    Object.setPrototypeOf(this, ApiError.prototype);
  }
}

export interface ApiFetchOptions extends RequestInit {
  /** Override the bearer token for this request (useful in Server Components). */
  token?: string | null;
}

interface ErrorResponseBody {
  code?: string;
  message?: string;
  details?: unknown;
  error?:
    | string
    | {
        code?: string;
        message?: string;
        details?: unknown;
      };
}

function getBaseUrl(): string {
  if (typeof window === "undefined" && process.env.INTERNAL_API_URL) {
    return process.env.INTERNAL_API_URL;
  }
  return process.env.NEXT_PUBLIC_API_URL ?? "http://localhost:8080";
}

function buildUrl(endpoint: string): string {
  if (/^https?:\/\//i.test(endpoint)) {
    return endpoint;
  }
  const base = getBaseUrl().replace(/\/+$/, "");
  const path = endpoint.startsWith("/") ? endpoint : `/${endpoint}`;
  return `${base}${path}`;
}

export async function apiFetch<T>(
  endpoint: string,
  options: ApiFetchOptions = {}
): Promise<T> {
  const { token, headers: customHeaders, body, ...restOptions } = options;

  const headers = new Headers(customHeaders);

  if (!headers.has("Content-Type") && !(body instanceof FormData)) {
    headers.set("Content-Type", "application/json");
  }

  const resolvedToken =
    token !== undefined
      ? token
      : typeof window !== "undefined"
        ? useAuthStore.getState().accessToken
        : null;

  if (resolvedToken && !headers.has("Authorization")) {
    headers.set("Authorization", `Bearer ${resolvedToken}`);
  }

  const response = await fetch(buildUrl(endpoint), {
    ...restOptions,
    headers,
    body,
  });

  const contentType = response.headers.get("content-type") ?? "";
  const isJson = contentType.includes("application/json");

  if (!response.ok) {
    let code = `HTTP_${response.status}`;
    let message = response.statusText || "Request failed";
    let details: unknown;

    if (isJson) {
      try {
        const data = (await response.json()) as ErrorResponseBody;
        if (typeof data.error === "object" && data.error !== null) {
          code = data.error.code ?? code;
          message = data.error.message ?? message;
          details = data.error.details;
        } else {
          code = data.code ?? code;
          message =
            data.message ??
            (typeof data.error === "string" ? data.error : message);
          details = data.details;
        }
      } catch {
        // Ignore JSON parse errors and keep default status-based message
      }
    }

    throw new ApiError(response.status, code, message, details);
  }

  if (response.status === 204 || !isJson) {
    return undefined as T;
  }

  return (await response.json()) as T;
}
