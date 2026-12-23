import * as THREE from "three"

const CUT = .87

// Rounded foil pouch, thinner around the edges.
function point(u, v, side) {
  const bulge = Math.pow(Math.max(0, Math.sin(Math.PI * u)), .55)
  const envelope = Math.pow(Math.max(0, Math.sin(Math.PI * v)), .55)
  const crimp = Math.max(0, (Math.abs(v - .5) - .435) / .065)

  const ripple = .011 * Math.sin(u * Math.PI * 42) * crimp

  const crease = .018 *
    Math.sin(u * 23 + v * 15) *
    Math.sin(v * 19 - u * 9) *
    bulge * envelope

  const rim = Math.min(
    1,
    u / .035,
    (1 - u) / .035,
    v / .035,
    (1 - v) / .035
  )

  const depth = (.028 + .17 * bulge * envelope + crease + ripple) * rim

  const seam = .009 * Math.sin(u * Math.PI * 29) * Math.sin(u * Math.PI * 47) * Math.max(0, 1 - Math.abs(v - CUT) / .035)

  return [
    (u * 2 - 1) * (.985 + .024 * Math.cos(v * Math.PI * 2)),
    (v - .5) * 3.35 + seam,
    side * depth
  ]
}

function surface(rows, cols, sample, reverse = false) {
  const positions = [], uv = [], indices = []

  for (let j = 0; j <= rows; j++) {
    for (let i = 0; i <= cols; i++) {
      const [position, u, v] = sample(i, j)

      positions.push(...position)
      uv.push(u, v)

      if (i === cols || j === rows) continue

      const a = j * (cols + 1) + i
      const b = a + cols + 1

      if (reverse) {
        indices.push(a, b, a + 1, a + 1, b, b + 1)
      } else {
        indices.push(a, a + 1, b, a + 1, b + 1, b)
      }
    }
  }

  const geometry = new THREE.BufferGeometry()

  geometry.setAttribute(
    "position",
    new THREE.Float32BufferAttribute(positions, 3)
  )

  geometry.setAttribute(
    "uv",
    new THREE.Float32BufferAttribute(uv, 2)
  )

  geometry.setIndex(indices)
  geometry.computeVertexNormals()

  return geometry
}

function face(low, high, side) {
  const cols = 64
  const rows = Math.max(8, Math.ceil((high - low) * 64))

  return surface(rows, cols, (i, j) => {
    const u = i / cols
    const v = low + (high - low) * j / rows

    return [
      point(u, v, side),
      side === 1 ? u : 1 - u,
      v
    ]
  }, side === -1)
}

function edge(low, high, type) {
  return surface(64, 1, (i, j) => {
    const t = j / 64

    const u = type === "left"
      ? 0
      : type === "right" ? 1 : t

    const v = type === "bottom"
      ? low
      : type === "top" ? high : low + t * (high - low)

    return [
      point(u, v, i === 0 ? 1 : -1),
      t,
      i
    ]
  }, true)
}

// The loose edge is crimped; the other edge is attached.
function backFlap(low, high) {
  const ribCount = 96
  const ribDepth = .025
  const rows = Math.ceil((high - low) * ribCount * 8)

  const profile = [
    [.500, .110, .5],
    [.510, .105, 1],
    [.520, .100, 1],
    [.535, .095, 1],
    [.550, .085, 0],
    [.575, .070, 0],
    [.600, .045, 0],
    [.615, .030, 0],
    [.630, .015, 0],
    [.640, .005, 0],
    [.650, -.004, 0]
  ]

  return surface(rows, profile.length - 1, (i, j) => {
    const v = low + (high - low) * j / rows
    const [u, depth, rib] = profile[i]
    const [x, y, z] = point(u, v, -1)

    const taper = Math.min(
      1,
      v / .035,
      (1 - v) / .035
    )

    const wave = Math.pow(
      .5 + .5 * Math.cos(v * Math.PI * 2 * ribCount),
      3
    )

    return [
      [x, y, z - .003 - (depth + wave * ribDepth * rib) * taper],
      1 - u,
      v
    ]
  }, true)
}

function section(low, high) {
  return [
    ["front", face(low, high, 1)],
    ["back", face(low, high, -1)],
    ["flap", backFlap(low, high)],

    ["edge", edge(low, high, low === 0 ? "top" : "bottom")]
  ]
}

function canvasTexture(canvas) {
  const texture = new THREE.CanvasTexture(canvas)
  texture.colorSpace = THREE.SRGBColorSpace

  return texture
}

function backTexture() {
  const canvas = document.createElement("canvas")

  canvas.width = 512
  canvas.height = 800

  const ctx = canvas.getContext("2d")
  const gold = "#d9bd78"

  const gradient = ctx.createLinearGradient(0, 0, 512, 800)

  gradient.addColorStop(0, "#0b1222")
  gradient.addColorStop(.5, "#111b2e")
  gradient.addColorStop(1, "#080e1b")

  ctx.fillStyle = gradient
  ctx.fillRect(0, 0, 512, 800)

  ctx.strokeStyle = "#80704e"
  ctx.lineWidth = 2
  ctx.strokeRect(22, 43, 468, 714)

  for (const y of [0, 755]) {
    const foil = ctx.createLinearGradient(0, y, 0, y + 45)

    foil.addColorStop(0, "#504124")
    foil.addColorStop(.5, gold)
    foil.addColorStop(1, "#584728")

    ctx.fillStyle = foil
    ctx.fillRect(0, y, 512, 45)

    ctx.fillStyle = "rgba(10,15,25,.38)"

    for (let x = 0; x < 512; x += 9) {
      ctx.fillRect(x, y, 3, 45)
    }
  }

  ctx.save()
  ctx.translate(256, 335)
  ctx.rotate(Math.PI / 4)

  ctx.fillStyle = "rgba(217,189,120,.10)"
  ctx.strokeStyle = gold
  ctx.lineWidth = 5

  ctx.fillRect(-76, -76, 152, 152)
  ctx.strokeRect(-76, -76, 152, 152)

  ctx.fillStyle = "rgba(217,189,120,.30)"
  ctx.lineWidth = 4

  ctx.fillRect(-33, -33, 66, 66)
  ctx.strokeRect(-33, -33, 66, 66)

  ctx.restore()

  ctx.fillStyle = "#fef3c7"
  ctx.textAlign = "center"
  ctx.textBaseline = "middle"
  ctx.font = "bold 66px Georgia, serif"
  ctx.fillText("XLegend", 256, 495)

  return canvasTexture(canvas)
}

export function createEnvironment(renderer) {
  const canvas = document.createElement("canvas")

  canvas.width = 1024
  canvas.height = 512

  const ctx = canvas.getContext("2d")

  for (const [color, x, y, w, h] of [
    ["#343b4b", 0, 0, 1024, 512],
    ["#f6f3ec", 55, 35, 140, 395],
    ["#a9c8f6", 435, 85, 75, 350],
    ["#ffe5bb", 805, 105, 95, 290],
    ["#111725", 0, 440, 1024, 72]
  ]) {
    ctx.fillStyle = color
    ctx.fillRect(x, y, w, h)
  }

  const source = canvasTexture(canvas)

  source.mapping = THREE.EquirectangularReflectionMapping

  const pmrem = new THREE.PMREMGenerator(renderer)
  const target = pmrem.fromEquirectangular(source)

  source.dispose()
  pmrem.dispose()

  return target
}

// Shared geometry, back texture and back materials.
export function createBoosterModel() {
  const sections = [
    section(0, CUT),
    section(CUT, 1)
  ]

  const texture = backTexture()

  const back = new THREE.MeshPhysicalMaterial({
    map: texture,
    metalness: .26,
    roughness: .38,
    clearcoat: .3
  })

  const flap = new THREE.MeshPhysicalMaterial({
    map: texture,
    metalness: .40,
    roughness: .32,
    clearcoat: .4,
    clearcoatRoughness: .25,
    side: THREE.DoubleSide
  })

  const materialsToDispose = [back, flap]

  return {
    create(frontTexture, color) {
      const front = new THREE.MeshPhysicalMaterial({
        map: frontTexture,
        metalness: .23,
        roughness: .34,
        clearcoat: .32,
        clearcoatRoughness: .27,
        envMapIntensity: .8
      })

      const edge = new THREE.MeshStandardMaterial({
        color,
        metalness: .68,
        roughness: .32,
        side: THREE.DoubleSide
      })

      const materials = { front, back, edge, flap }

      materialsToDispose.push(front, edge)

      const pack = new THREE.Group()

      for (const meshes of sections) {
        const group = new THREE.Group()

        for (const [name, geometry] of meshes) {
          group.add(
            new THREE.Mesh(geometry, materials[name])
          )
        }

        pack.add(group)
      }

      return pack
    },

    dispose() {
      for (const meshes of sections) {
        for (const [, geometry] of meshes) {
          geometry.dispose()
        }
      }

      materialsToDispose.forEach(material => material.dispose())
      texture.dispose()
    }
  }
}