import type { ServerTransport } from '../../src/omk_example_ts/client/notes-server-link'

export interface SentRequest {
  readonly eventName: string
  readonly args: readonly unknown[]
}

export interface FakeServerTransport extends ServerTransport {
  readonly sent: SentRequest[]
  reply(requestId: unknown, result: unknown): void
}

export function createFakeServerTransport(): FakeServerTransport {
  const sent: SentRequest[] = []
  const listeners: ((requestId: unknown, result: unknown) => void)[] = []
  return {
    sent,
    send: (eventName, ...args) => void sent.push({ eventName, args }),
    onReply: (listener) => void listeners.push(listener),
    reply: (requestId, result) => listeners.forEach((listener) => listener(requestId, result)),
  }
}
