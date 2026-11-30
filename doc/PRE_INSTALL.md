Catodon is installed from source and must build its backend and frontend.

- The installation takes about **3 minutes** on a 2 vCPU server.
- It peaks at about **3 GB of RAM** while building. Treat **4 GB** as the
  minimum, and add swap on a smaller VPS, or the build may be killed for
  running out of memory.
- Around **5 GB of disk space** are used by the sources and dependencies, before
  the database and uploads grow.
- After installation the service uses roughly **800 MB to 1 GB of RAM** at
  idle; allow 2 GB so that media transcoding and federation have headroom.
