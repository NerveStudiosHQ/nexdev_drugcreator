import { useEffect } from 'react'

const resourceName =
  typeof window.GetParentResourceName === 'function'
    ? window.GetParentResourceName()
    : 'nexdev_drugcreator'

export async function fetchNui(event, data = {}) {
  try {
    const resp = await fetch(`https://${resourceName}/${event}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify(data),
    })
    return await resp.json()
  } catch {
    return null
  }
}

export function useNuiEvent(handler) {
  useEffect(() => {
    const listener = (e) => {
      if (e.data && e.data.action) handler(e.data)
    }
    window.addEventListener('message', listener)
    return () => window.removeEventListener('message', listener)
  }, [handler])
}
