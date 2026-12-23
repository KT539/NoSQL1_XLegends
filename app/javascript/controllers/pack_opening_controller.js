import { Controller } from "@hotwired/stimulus"
import { BoosterScene } from "controllers/booster_scene"

export default class extends Controller {
  static targets = ["stage", "tear", "results", "stack", "card", "summary", "summaryCards", "continue"]
  static values = { packs: Array, homeUrl: String }

  connect() {
    this.generation = (this.generation || 0) + 1
    this.phase = "ready"
    this.pointer = undefined
    this.peek = null
    this.peekReturn = null
    const transferredScene = this.stageTarget.openingScene
    delete this.stageTarget.openingScene
    if (!transferredScene) this.stageTarget.replaceChildren()
    this.stageTarget.classList.remove("hidden")
    this.tearTarget.classList.add("hidden")
    this.tearTarget.disabled = false
    this.resultsTarget.classList.remove("flex")
    this.resultsTarget.classList.add("hidden")
    this.stackTarget.style.transform = ""
    this.summaryTarget.classList.remove("flex")
    this.summaryTarget.classList.add("hidden")
    this.summaryCardsTarget.replaceChildren()
    this.element.classList.add("touch-none")
    this.cardTargets.forEach((card, index) => {
      card.getAnimations().forEach(animation => animation.cancel())
      const turn = card.querySelector('[data-face="turn"]')
      turn.getAnimations().forEach(animation => animation.cancel())
      turn.style.transform = "rotateY(0deg)"
      card.setAttribute("aria-hidden", "true")
      card.disabled = true
      card.style.visibility = "hidden"
      card.style.transform = ""
      card.style.zIndex = this.cardTargets.length - index
      card.setAttribute("aria-label", `Reveal card ${index + 1}`)
      card.querySelector('[data-face="front"]').setAttribute("aria-hidden", "true")
      const back = card.querySelector('[data-face="back"]')
      if (!back.complete || !back.naturalWidth) {
        back.style.backgroundColor = "#101b2f"
        back.style.borderRadius = "6%"
        const clearBackFallback = () => {
          back.style.backgroundColor = ""
          back.style.borderRadius = ""
        }
        back.addEventListener("load", clearBackFallback, { once: true })
        back.decode?.().then(clearBackFallback).catch(() => {})
      }
    })

    this.progress = 0
    this.direction = 1
    this.revealed = 0
    this.flipping = false
    this.ghosts = new Set()
    this.reducedMotion = matchMedia("(prefers-reduced-motion: reduce)").matches

    if (!this.packsValue.length) {
      this.extractCards()
      return
    }

    try {
      this.scene = transferredScene || new BoosterScene(this.stageTarget, this.packsValue, () => {}, () => this.extractCards(), true)
      if (transferredScene) this.scene.resize()
      this.resizeObserver = new ResizeObserver(() => this.placeTear())
      this.resizeObserver.observe(this.stageTarget)

      if (!transferredScene && !this.reducedMotion) {
        this.stageTarget.animate([{ opacity: 0, transform: "scale(.84)" }, { opacity: 1, transform: "scale(1)" }], { duration: 360, easing: "ease-out" })
      }

      this.placeTear()
    } catch (error) {
      console.error(error)
      this.extractCards()
    }
  }

  disconnect() {
    this.phase = "closed"
    this.generation++
    this.releasePointer()
    this.releasePeek()
    this.stageTarget.getAnimations().forEach(animation => animation.cancel())
    this.cardTargets.forEach(card => {
      card.getAnimations().forEach(animation => animation.cancel())
      card.querySelector('[data-face="turn"]').getAnimations().forEach(animation => animation.cancel())
    })
    clearTimeout(this.revealTimer)
    clearTimeout(this.liftTimer)
    this.resolveRevealWait?.()
    this.resolveRevealWait = null
    cancelAnimationFrame(this.frame)
    this.resolveLift?.()
    this.ghosts?.forEach(ghost => ghost.remove())
    this.ghosts?.clear()
    this.resizeObserver?.disconnect()
    this.scene?.dispose()
    this.scene = null
  }

  placeTear() {
    if (this.phase !== "ready" || !this.scene || this.pointer !== undefined) return

    const rect = this.scene.openingHandleRect()
    Object.assign(this.tearTarget.style, {
      left: `${rect.left}px`, top: `${rect.top}px`,
      width: `${rect.width}px`, height: `${rect.height}px`
    })

    this.tearTarget.classList.remove("hidden")
  }

  tearEntry(from, to, bounds) {
    let enter = 0, leave = 1

    for (const [axis, min, max] of [["x", bounds.left, bounds.right], ["y", bounds.top, bounds.bottom]]) {
      const delta = to[axis] - from[axis]
      if (delta === 0) {
        if (from[axis] < min || from[axis] > max) return null
        continue
      }

      const a = (min - from[axis]) / delta, b = (max - from[axis]) / delta
      enter = Math.max(enter, Math.min(a, b))
      leave = Math.min(leave, Math.max(a, b))
      if (enter > leave) return null
    }

    return from.x + (to.x - from.x) * enter
  }

  startTear(event) {
    if (this.phase !== "ready" || !this.scene || this.pointer !== undefined || !event.isPrimary || event.button !== 0) return

    event.preventDefault()
    const point = { x: event.clientX, y: event.clientY }
    this.pointer = event.pointerId
    this.tearPoint = point
    this.tearDown = point
    this.startX = this.tearEntry(point, point, this.tearTarget.getBoundingClientRect())
    this.startedOnTear = this.startX !== null
    this.startProgress = this.progress
    this.suppressClick = false
    this.element.setPointerCapture(event.pointerId)
  }

  dragTear(event) {
    if (event.pointerId !== this.pointer || this.phase !== "ready") return

    const point = { x: event.clientX, y: event.clientY }
    if (Math.hypot(point.x - this.tearDown.x, point.y - this.tearDown.y) > 6) this.suppressClick = true
    const previous = this.tearPoint
    this.tearPoint = point

    if (this.startX === null) {
      this.startX = this.tearEntry(previous, point, this.tearTarget.getBoundingClientRect())
      if (this.startX === null) return
    }

    const offset = point.x - this.startX
    if (Math.abs(offset) <= 6) return

    if (this.progress === 0) this.direction = Math.sign(offset) || 1
    const advance = Math.max(0, offset * this.direction) / Math.max(60, this.tearTarget.clientWidth * .95)
    this.progress = Math.max(this.progress, Math.min(this.startProgress + advance, .9))
    try {
      this.scene.tearTop(this.progress, this.direction)
    } catch (error) {
      console.error(error)
      this.extractCards()
      return
    }

    if (this.progress >= .9) this.finishTear()
  }

  endTear(event) {
    if (event.pointerId !== this.pointer) return

    this.dragTear(event)
    const clickedTear = this.startedOnTear && !this.suppressClick
    this.releasePointer()

    if (this.phase === "ready" && (this.progress >= .88 || clickedTear)) this.finishTear()
  }

  cancelTear(event) {
    if (event.type === "lostpointercapture" && event.target !== this.element) return
    if (event.pointerId === this.pointer) this.releasePointer()
  }

  releasePointer() {
    const pointer = this.pointer
    this.pointer = undefined
    if (pointer !== undefined && this.element.hasPointerCapture(pointer)) this.element.releasePointerCapture(pointer)
  }

  clickTear(event) {
    if (event.detail === 0) this.finishTear()
  }

  finishTear() {
    if (this.phase !== "ready") return

    this.phase = "tearing"
    this.releasePointer()

    const from = this.progress
    const started = performance.now()
    const duration = this.reducedMotion ? 130 : 380

    const step = now => {
      if (this.phase !== "tearing") return

      const t = Math.min((now - started) / duration, 1)
      try {
        this.scene.tearTop(from + (1 - from) * t, this.direction)
      } catch (error) {
        console.error(error)
        this.extractCards()
        return
      }

      if (t < 1) {
        this.frame = requestAnimationFrame(step)
      } else {
        this.extractCards()
      }
    }

    this.frame = requestAnimationFrame(step)
  }

  openingArea() {
    const stage = this.stageTarget.getBoundingClientRect()
    const root = this.element.getBoundingClientRect()
    return { width: stage.width || root.width || window.innerWidth, height: stage.height || root.height || Math.max(1, window.innerHeight - 80) }
  }

  measureCard() {
    try {
      const rect = this.scene?.openingCardRect(0)
      if (rect && Number.isFinite(rect.width) && Number.isFinite(rect.height) && rect.width > 0 && rect.height > 0) {
        return { width: rect.width, height: rect.height }
      }
    } catch (error) {
      console.error(error)
    }

    const stage = this.openingArea()
    const width = Math.min(stage.width * .44, stage.height * .42)
    return { width, height: width * 1.4 }
  }

  cardOrigin(index, size) {
    try {
      const rect = this.scene?.openingCardRect(index)
      if (rect && [rect.left, rect.top, rect.width, rect.height].every(Number.isFinite) && rect.width > 0 && rect.height > 0) return rect
    } catch (error) {
      console.error(error)
    }

    const stage = this.stageTarget.getBoundingClientRect()
    const target = this.stackTarget.getBoundingClientRect()
    return {
      left: (stage.width > 0 ? stage.left + stage.width / 2 : target.left + target.width / 2) - size.width / 2,
      top: stage.height > 0 ? stage.top + stage.height * .15 : target.top,
      width: size.width, height: size.height
    }
  }

  makeGhost(origin) {
    const ghost = document.createElement("div")
    ghost.setAttribute("aria-hidden", "true")
    ghost.style.cssText = "position:fixed;z-index:25;pointer-events:none;will-change:transform;transform-origin:top center"
    ghost.style.width = `${origin.width}px`
    ghost.style.height = `${origin.height}px`
    ghost.style.left = `${origin.left}px`
    ghost.style.top = `${origin.top}px`
    ghost.append(this.cardTargets[0].querySelector('[data-face="back"]').cloneNode(true))
    document.body.append(ghost)
    this.ghosts.add(ghost)
    return ghost
  }

  liftCards(size) {
    const started = performance.now()
    const liftDuration = this.reducedMotion ? 220 : 580
    const slideDuration = this.reducedMotion ? 260 : 710
    const dropDuration = this.reducedMotion ? 120 : 320
    const generation = this.generation
    let use3D = !!this.scene?.openingCardMeshes?.length
    let ghost, slideStart, origin

    return new Promise((resolve, reject) => {
      this.resolveLift = resolve

      const animate = now => {
        if (this.phase !== "extracting" || generation !== this.generation) {
          resolve()
          return
        }

        const elapsed = now - started
        const lift = Math.max(0, Math.min((elapsed - dropDuration) / liftDuration, 1))

        if (use3D && !ghost) {
          try {
            this.scene.lowerOpeningPack(Math.min(elapsed / dropDuration, 1))
            this.cardTargets.forEach((_, index) => this.scene.liftOpeningCard(index, lift))
          } catch (error) {
            console.error(error)
            use3D = false
          }
        }

        if (lift < 1 && !ghost) {
          this.frame = requestAnimationFrame(step)
          return
        }

        if (!ghost) {
          origin = this.cardOrigin(0, size)
          const target = this.stackTarget.getBoundingClientRect()
          const centerOffset = origin.left + origin.width / 2 - (target.left + target.width / 2)
          this.stackTarget.style.transform = `translateX(${centerOffset}px)`
          ghost = this.makeGhost(origin)
          slideStart = now
          if (use3D) {
            try {
              this.cardTargets.forEach((_, index) => this.scene.hideOpeningCard(index))
            } catch (error) {
              console.error(error)
            }
          }
        }

        const target = this.stackTarget.getBoundingClientRect()
        const t = Math.min((now - slideStart) / slideDuration, 1)
        const eased = 1 - Math.pow(1 - t, 3)
        const dy = target.top - origin.top
        const scaleX = 1 + (target.width / origin.width - 1) * eased
        const scaleY = 1 + (target.height / origin.height - 1) * eased
        ghost.style.transform = `translateY(${dy * eased}px) scale(${scaleX}, ${scaleY})`

        if (t < 1) {
          this.frame = requestAnimationFrame(step)
        } else {
          ghost.remove()
          this.ghosts.delete(ghost)
          this.resolveLift = null
          resolve()
        }
      }

      const step = now => {
        try {
          animate(now)
        } catch (error) {
          reject(error)
        }
      }

      this.frame = requestAnimationFrame(step)
    })
  }

  async extractCards() {
    if (!["ready", "tearing"].includes(this.phase)) return
    this.phase = "extracting"
    this.releasePointer()
    const generation = this.generation
    const size = this.measureCard()
    const stage = this.openingArea()
    const scale = Math.min(1.5, stage.width * .8 / size.width, Math.max(1, stage.height - 16) / size.height)
    this.stackTarget.style.width = `${size.width * scale}px`
    this.stackTarget.style.height = `${size.height * scale}px`

    this.tearTarget.classList.add("hidden")
    this.resultsTarget.classList.remove("hidden")
    this.resultsTarget.classList.add("flex")

    try {
      await Promise.race([
        this.liftCards(size),
        new Promise(resolve => { this.liftTimer = setTimeout(resolve, 3500) })
      ])
    } catch (error) {
      console.error("Booster extraction:", error)
    }

    if (this.phase !== "extracting" || generation !== this.generation) return

    clearTimeout(this.liftTimer)
    cancelAnimationFrame(this.frame)
    this.resolveLift?.()
    this.resolveLift = null
    this.ghosts.forEach(ghost => ghost.remove())
    this.ghosts.clear()
    try {
      this.positionStack()
    } catch (error) {
      console.error(error)
      this.cardTargets.forEach((card, index) => {
        card.style.transform = ""
        card.style.visibility = index === 0 ? "" : "hidden"
      })
    }
    this.phase = "reveal"
    this.enableCard()

    try {
      const fade = this.stageTarget.animate([{ opacity: 1 }, { opacity: 0 }], { duration: this.reducedMotion ? 100 : 260, fill: "forwards" })
      await fade.finished.catch(() => {})
      fade.cancel()
    } catch (error) {
      console.error(error)
    }

    if (generation !== this.generation) return

    this.stageTarget.classList.add("hidden")
    this.resizeObserver?.disconnect()
    try {
      this.scene?.dispose()
    } catch (error) {
      console.error(error)
    }
    this.scene = null
  }

  enableCard() {
    const card = this.cardTargets[this.revealed]
    card.style.visibility = ""
    card.removeAttribute("aria-hidden")
    card.disabled = false
    card.focus({ preventScroll: true })
  }

  canReveal(card) {
    return this.phase === "reveal" && !this.flipping && !this.peek && !card.disabled && card === this.cardTargets[this.revealed]
  }

  stackPosition(depth, offset = 0) {
    const x = offset * (.45 - depth * .25)
    return `translateX(${x}px) perspective(1200px) rotateY(${offset * .3}deg)`
  }

  positionStack(offset = 0, animate = false) {
    const moves = this.cardTargets.slice(this.revealed).map((card, depth) => {
      const from = animate ? getComputedStyle(card).transform : null
      card.getAnimations().forEach(animation => animation.cancel())
      card.style.transform = this.stackPosition(depth, offset)
      if (depth === 0 || offset !== 0) card.style.visibility = ""
      else if (!animate) card.style.visibility = "hidden"
      if (animate) return card.animate([{ transform: from }, { transform: card.style.transform }], { duration: this.reducedMotion ? 120 : 240, easing: "ease-out" }).finished.catch(() => {})
    })
    return Promise.all(moves)
  }

  startPeek(event) {
    if (this.phase !== "reveal" || this.flipping || this.peek || !event.isPrimary || event.button !== 0) return
    if (this.cardTargets.length - this.revealed < 2 || event.target.closest('[data-pack-opening-target="card"]')) return

    event.preventDefault()
    this.peekReturn = null
    this.peek = { id: event.pointerId, x: event.clientX }
    this.resultsTarget.setPointerCapture(event.pointerId)
    this.positionStack()
  }

  dragPeek(event) {
    if (!this.peek || event.pointerId !== this.peek.id) return

    const limit = Math.min(110, this.stackTarget.clientWidth * .45)
    const offset = Math.max(-limit, Math.min(limit, event.clientX - this.peek.x))
    this.positionStack(offset)
  }

  releasePeek() {
    const peek = this.peek
    this.peek = null
    if (peek && this.resultsTarget.hasPointerCapture(peek.id)) this.resultsTarget.releasePointerCapture(peek.id)
  }

  async endPeek(event) {
    if (!this.peek || event.pointerId !== this.peek.id) return

    this.releasePeek()
    const generation = this.generation
    const token = this.peekReturn = {}
    await this.positionStack(0, true)
    if (this.peekReturn === token && generation === this.generation && !this.peek && !this.flipping) this.positionStack()
  }

  async reveal(event) {
    const card = event.currentTarget
    if (!this.canReveal(card)) return

    this.peekReturn = null
    this.positionStack()
    this.flipping = true
    card.disabled = true
    const generation = this.generation
    const active = () => this.phase === "reveal" && generation === this.generation
    const turn = card.querySelector('[data-face="turn"]')
    const front = card.querySelector('[data-face="front"]')
    const finish = "rotateY(180deg)"

    const flip = turn.animate([{ transform: "rotateY(0deg)" }, { transform: finish }], { duration: this.reducedMotion ? 200 : 420, easing: "ease-in-out", fill: "forwards" })
    await flip.finished.catch(() => {})
    if (!active()) return

    turn.style.transform = finish
    flip.cancel()
    front.setAttribute("aria-hidden", "false")
    card.setAttribute("aria-label", front.alt)

    await new Promise(resolve => {
      this.resolveRevealWait = resolve
      this.revealTimer = setTimeout(() => {
        this.resolveRevealWait = null
        resolve()
      }, 1000)
    })
    if (!active()) return

    const next = this.cardTargets[this.revealed + 1]
    if (next) next.style.visibility = ""

    const exit = card.animate([{ transform: "translateX(0)", opacity: 1 }, { transform: "translateX(-130%) rotate(-8deg)", opacity: 0 }], { duration: this.reducedMotion ? 120 : 300, easing: "ease-in", fill: "forwards" })
    await exit.finished.catch(() => {})
    if (!active()) return

    card.style.visibility = "hidden"
    card.setAttribute("aria-hidden", "true")
    exit.cancel()
    this.revealed++
    this.flipping = false

    if (next) {
      this.positionStack()
      this.enableCard()
    } else {
      this.showSummary()
    }
  }

  showSummary() {
    this.phase = "summary"
    const images = this.cardTargets.map((card, index) => {
      const image = card.querySelector('[data-face="front"]').cloneNode(false)
      image.className = "col-span-2 block w-full object-contain"
      image.removeAttribute("style")
      image.removeAttribute("aria-hidden")
      image.removeAttribute("data-face")
      if (index === 3) image.style.gridColumn = "2 / span 2"
      return image
    })

    this.summaryCardsTarget.replaceChildren(...images)
    this.stageTarget.classList.add("hidden")
    this.resultsTarget.classList.remove("flex")
    this.resultsTarget.classList.add("hidden")
    this.summaryTarget.classList.remove("hidden")
    this.summaryTarget.classList.add("flex")
    this.element.classList.remove("touch-none")
    this.continueTarget.focus({ preventScroll: true })
  }

  continueOpening() {
    if (this.phase === "summary") window.location.assign(this.homeUrlValue)
  }
}
