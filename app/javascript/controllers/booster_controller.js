import { Controller } from "@hotwired/stimulus"
import { BoosterScene } from "controllers/booster_scene"

const SELECTED_BOOSTER_KEY = "xlegend:selected-booster"

export default class extends Controller {
  static targets = [
    "stage",
    "status",
    "gameId",
    "form",
    "countdown",
    "arrow"
  ]

  static values = {
    packs: Array,
    cooldown: Number
  }

  connect() {
    this.stageTarget.replaceChildren()
    this.failed = new Set()
    this.submitting = false
    this.arrowTargets.forEach(arrow => arrow.classList.remove("hidden"))

    this.cooldownEnd =
      performance.now() + this.cooldownValue * 1000

    this.updateCollection(null)

    this.timer = setInterval(() => {
      this.updateCountdown()
    }, 250)

    try {
      this.scene = new BoosterScene(
        this.stageTarget,
        this.packsValue,
        index => this.updateCollection(index),
        index => this.textureError(index),
        false,
        this.savedBoosterIndex(),
        index => this.openPack(index)
      )
    } catch (error) {
      console.error(error)

      this.statusTarget.textContent =
        "Unable to load boosters."

      this.statusTarget.hidden = false

      this.updateCollection(null)
    }
  }

  disconnect() {
    clearInterval(this.timer)

    this.scene?.dispose()
    this.scene = null
  }

  previous() {
    this.scene?.move(-1)
  }

  next() {
    this.scene?.move(1)
  }

  savedBoosterIndex() {
    try {
      const saved = sessionStorage.getItem(SELECTED_BOOSTER_KEY)
      if (!saved) return 0
      return Math.max(0, this.packsValue.findIndex(pack => pack.game_id === saved))
    } catch {
      return 0
    }
  }

  updateCollection(index) {
    this.index = index
    const gameId = this.packsValue[index]?.game_id

    if (gameId) {
      try { sessionStorage.setItem(SELECTED_BOOSTER_KEY, gameId) } catch {}
    }

    this.updateCountdown()
  }

  remainingSeconds() {
    return Math.max(
      0,
      Math.ceil(
        (this.cooldownEnd - performance.now()) / 1000
      )
    )
  }

  updateCountdown() {
    const remaining = this.remainingSeconds()
    this.gameIdTarget.value = this.packsValue[this.index]?.game_id || ""
    const minutes = String(Math.floor(remaining / 60)).padStart(2, "0")
    const seconds = String(remaining % 60).padStart(2, "0")
    this.countdownTarget.hidden = remaining === 0 || this.submitting
    this.countdownTarget.textContent = this.countdownTarget.hidden ? "" : `${minutes}:${seconds}`
  }

  canOpen(index = this.index) {
    return !!this.scene && index === this.index && !this.submitting && this.remainingSeconds() === 0 && !!this.packsValue[index]?.game_id && !this.failed.has(index)
  }

  openPack(index) {
    if (this.canOpen(index)) this.formTarget.requestSubmit()
  }

  async submit(event) {
    event.preventDefault()
    if (!this.canOpen()) return

    const form = event.currentTarget
    const body = new FormData(form)
    this.submitting = true
    this.arrowTargets.forEach(arrow => arrow.classList.add("hidden"))
    this.updateCountdown()

    try {
      const [response] = await Promise.all([
        fetch(form.action, { method: "POST", body, credentials: "same-origin", headers: { Accept: "text/html" } }),
        this.scene.focusOpening()
      ])

      if (!this.element.isConnected) return

      const page = new DOMParser().parseFromString(await response.text(), "text/html")
      const opening = page.querySelector('[data-controller~="pack-opening"]')

      if (!response.ok || !opening) {
        window.location.assign(response.url || "/")
        return
      }

      const view = document.importNode(opening, true)
      const stage = this.stageTarget
      stage.openingScene = this.scene
      this.scene = null
      stage.className = "absolute inset-0"
      stage.removeAttribute("data-booster-target")
      stage.setAttribute("data-pack-opening-target", "stage")
      view.querySelector('[data-pack-opening-target="stage"]').replaceWith(stage)
      this.element.replaceWith(view)
    } catch (error) {
      console.error(error)
      // The server may already have saved the pack; do not send a second POST.
      window.location.reload()
    }
  }

  textureError(index) {
    this.failed.add(index)

    this.statusTarget.textContent =
      "Unable to load a booster texture."

    this.statusTarget.hidden = false

    this.updateCollection(this.index)
  }
}
