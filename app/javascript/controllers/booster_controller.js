import { Controller } from "@hotwired/stimulus"
import { BoosterScene } from "controllers/booster_scene"

export default class extends Controller {
  static targets = [
    "stage",
    "status",
    "gameId",
    "openButton"
  ]

  static values = {
    packs: Array,
    cooldown: Number
  }

  connect() {
    this.stageTarget.replaceChildren()
    this.failed = new Set()
    this.submitting = false

    this.cooldownEnd =
      performance.now() + this.cooldownValue * 1000

    this.updateCollection(null)

    this.timer = setInterval(() => {
      this.updateOpenButton()
    }, 250)

    try {
      this.scene = new BoosterScene(
        this.stageTarget,
        this.packsValue,
        index => this.updateCollection(index),
        index => this.textureError(index)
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

  updateCollection(index) {
    this.index = index
    this.updateOpenButton()
  }

  remainingSeconds() {
    return Math.max(
      0,
      Math.ceil(
        (this.cooldownEnd - performance.now()) / 1000
      )
    )
  }

  updateOpenButton() {
    const gameId =
      this.packsValue[this.index]?.game_id

    const remaining = this.remainingSeconds()

    this.gameIdTarget.value = gameId || ""

    this.openButtonTarget.disabled =
      !gameId ||
      this.failed.has(this.index) ||
      remaining > 0 ||
      this.submitting

    if (this.submitting) {
      this.openButtonTarget.value = "Opening..."
    } else if (remaining > 0) {
      const minutes = String(
        Math.floor(remaining / 60)
      ).padStart(2, "0")

      const seconds = String(
        remaining % 60
      ).padStart(2, "0")

      this.openButtonTarget.value =
        `Next pack: ${minutes}:${seconds}`
    } else {
      this.openButtonTarget.value = "Open Pack"
    }
  }

  submit(event) {
    if (
      this.submitting ||
      this.remainingSeconds() > 0 ||
      !this.gameIdTarget.value ||
      this.failed.has(this.index)
    ) {
      event.preventDefault()
      return
    }

    this.submitting = true
    this.updateOpenButton()
  }

  textureError(index) {
    this.failed.add(index)

    this.statusTarget.textContent =
      "Unable to load a booster texture."

    this.statusTarget.hidden = false

    this.updateCollection(this.index)
  }
}
