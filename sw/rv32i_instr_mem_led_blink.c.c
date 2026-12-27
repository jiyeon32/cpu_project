//RAM : base address 0x1000_0000
//GPO : base address 0x2000_0000
//GPO : CTR : 0x20000000u, ODR : 0x20000004u
//GPI : base address 0x2000_1000
//GPI : DDR : 0x20000100u, IDR : 0x20000100u
//GPIO : base address 0x2000_2000
//GPIO : DDR : 0x20000200u, IDR : 0x20000204u, ODR : 0x20000008


// SYSTEM DEFINE
#define __IO            volatile
#define SYS_ERROR       (-1)
#define SYS_OK          (1)

typedef struct {
    __IO unsigned int DDR;  //offset address 00
    __IO unsigned int ODR;  //offset address 04
} GPO_typedef;


typedef struct {
    __IO unsigned int DDR;
    __IO unsigned int IDR;
} GPI_typedef;


typedef struct {
    __IO unsigned int DDR;  //offset address 00
    __IO unsigned int IDR;  //offset address 04
    __IO unsigned int ODR;  //offset address 08
} GPIO_typedef;


#define GPO_BASE    (0x20000000u)
#define GPI_BASE    (0x20001000u)
#define GPIO_BASE   (0x20002000u)   // hex : 0x20002000 , u:unsigned

#define GPOA         ((GPO_typedef *) GPO_BASE)
#define GPIB         ((GPI_typedef *) GPI_BASE)
#define GPIOC        ((GPIO_typedef *) GPIO_BASE)

void delay_ms(int ms);
int GPO_init (GPO_typedef *gpo, unsigned control);
void GPI_init (GPI_typedef *gpi, unsigned control);  
void GPO_write(GPO_typedef *gpo, unsigned wdata); 
unsigned int GPI_read(GPI_typedef *gpi);
void app_led_blink(unsigned int blink_time);
int sys_init(void);

int main(void){
    // //GPO
    // __IO unsigned int *gpo_ddr = 
    //         (__IO unsigned int *)0x20000000u;
    // __IO unsigned int *gpo_odr =
    //         (__IO unsigned int *)0x20000004u;

    // //GPI
    // __IO unsigned int *gpi_ddr = 
    //         (__IO unsigned int *)0x20001000u;
    // __IO unsigned int *gpi_idr =
    //         (__IO unsigned int *)0x20001004u;

    int ret = 0;
    unsigned int read_sw = 0;

    //SYSTEM INIT
    ret = sys_init();
    if(ret != SYS_OK){
        return SYS_ERROR;
    }
        // gpo ddr : 0xa5 write
        GPO_write(GPOA, 0xa5);
        delay_ms(1000);
        GPO_write(GPOA, 0x00);

    while(1){
        app_led_blink(500);

//        read_sw = GPI_read(GPIB);
//        GPO_write(GPOA, read_sw);
//        delay_ms(500);
//        GPO_write(GPOA, 0x00);
//        delay_ms(500);

        //led blink
        // to read sw [7:0]
        // read_sw = *gpi_idr;
        //to write from led [7:0]
        // *gpo_odr = read_sw;
        // delay_ms(500);
        // *gpo_odr = 0x00;
    }  //loop

    return 0;
}

/////////////////////////////////
//application layer
/////////////////////////////////
void delay_ms(int ms){
    //no op, 100Mhz, CPI = 4
    int temp = 0;
    for(__IO int i=0; i < ms; i++){
        for(__IO int j=0; j<5000; j++);
    }
}

//blink_time : msec 
void app_led_blink(unsigned int blink_time){
    // to read from sw[7:0]
    unsigned int read_sw=0;

    read_sw=GPI_read(GPIB);
    
    //to write from led[7:0]
    GPO_write(GPOA, read_sw);
    delay_ms(blink_time);
    GPO_write(GPOA, 0x00);
    delay_ms(blink_time);
}
////////////////////////////////////////
//Hardware abstract layer
////////////////////////////////////////

// IO, periphral system init function
int sys_init(void){
    int ret = GPO_init(GPOA, 0xff);
    if(ret != SYS_OK)
        return ret;
    GPI_init(GPIB, 0xff);
        return SYS_OK;
}


// int GPO_init (GPO_typedef *gpo, unsigned control){
//     int ret = false;
//     ret = gpo -> DDR;
//     if(ret = 0x00)
//         return SYS_ERROR;
//     gpo -> DDR = control;
//         return SYS_OK;
// }




int GPO_init(GPO_typedef *gpo, unsigned control){
    gpo -> DDR = control;
    if(gpo -> DDR != control)   
        return SYS_ERROR;
    return SYS_OK;
}

//GPI port init
void GPI_init (GPI_typedef *gpi, unsigned control){
    gpi -> DDR = control;
}



// GPO write
void GPO_write(GPO_typedef *gpo, unsigned wdata){
    gpo -> ODR = wdata;
}
// GPI read
unsigned int GPI_read(GPI_typedef *gpi){
    return gpi -> IDR;
}

//led blink function(HAL방식)
//delay argument(blink 기능)