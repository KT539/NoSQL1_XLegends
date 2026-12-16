import { Controller } from "@hotwired/stimulus"
import { BoosterScene } from "controllers/booster_scene"

export default class extends Controller {
  static targets = ["stage", "status", "gameId", "openButton"]
  static values = { packs: Array }

  connect() {
    this.stageTarget.replaceChildren()
    this.failed = new Set()
    this.updateCollection(null)

    try {
      this.scene = new BoosterScene(
        this.stageTarget,
        this.packsValue,
        index => this.updateCollection(index),
        index => this.textureError(index)
      )
    } catch (error) {
      console.error(error)

      this.statusTarget.textContent = "Unable to load boosters."
      this.statusTarget.hidden = false

      this.updateCollection(null)
    }
  }

  disconnect() {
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

    const gameId = this.packsValue[index]?.game_id

    this.gameIdTarget.value = gameId || ""
    this.openButtonTarget.disabled = !gameId || this.failed.has(index)
  }

  textureError(index) {
    this.failed.add(index)

    this.statusTarget.textContent = "Unable to load a booster texture."
    this.statusTarget.hidden = false

    this.updateCollection(this.index)
  }
}