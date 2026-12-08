# Job resources per species, from the pilot fits on Eucleia (2026-11-20; one fit = one fold).
#   ling 30 km: 6.5 min, 1.7 GB   tusk 20 km: 70 min, 3.0 GB   tusk 15 km: 122 min, 3.7 GB
# Devel test on Olivia: a 2 500-haul smoke fit used 2.3 GB (R plus the loaded packages), so the
# memory has ~1 GB more than the Eucleia pilot peaks.
# Billing per task-hour = max(cpus, 0.34 x GiB requested); unused time is refunded.
ASM_MEM=16G; ASM_TIME=02:00:00
case "$SPECIES" in
  ling)
    FIT_MEM=7000M;  FIT_TIME=01:00:00   # 3.5 G ran out of memory in the index prediction (2026-11-20)
    RETRY_MEM_FACTOR=2
    CV_CPUS=10;     CV_MEM=3000M;  CV_TIME=02:00:00
    MESH_FINE_KM=0; CV_MEM_MESH=3000M; CV_TIME_MESH=03:00:00 ;;
  tusk)
    ASM_MEM=64G   # 16 G ran out of memory when combining the stage's fits and CV results (2026-11-20)
    FIT_MEM=9000M;  FIT_TIME=03:00:00   # 5 G ran out of memory in the index prediction after the fit (2026-11-20)
    RETRY_MEM_FACTOR=2   # a failed candidate (e.g. out of memory: AR1 with extra time steps) retries with twice the memory
    CV_CPUS=10;     CV_MEM=4000M;  CV_TIME=04:00:00
    # the 10 km cutoff (about 3 300 vertices) runs as its own task with more memory and time
    MESH_FINE_KM=10; CV_MEM_FINE=6000M; CV_TIME_FINE=14:00:00
    CV_MEM_MESH=4500M; CV_TIME_MESH=05:00:00 ;;
esac
